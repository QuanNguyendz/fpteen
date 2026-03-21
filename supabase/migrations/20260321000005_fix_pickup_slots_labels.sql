-- Improve pickup slot labels and handling of 24h horizon

CREATE OR REPLACE FUNCTION public.get_store_pickup_slots(
  p_store_id UUID,
  p_from TIMESTAMPTZ,
  p_to TIMESTAMPTZ
)
RETURNS TABLE (
  slot_start TIMESTAMPTZ,
  slot_end TIMESTAMPTZ,
  slot_label TEXT,
  capacity_per_slot INT,
  order_count INT,
  remaining INT
)
LANGUAGE plpgsql STABLE AS $$
DECLARE
  v_slot_size_minutes INT;
  v_max_orders_per_slot INT;
  v_opening_time TIME;
  v_closing_time TIME;
  v_tz TEXT := 'Asia/Ho_Chi_Minh';

  v_from_local TIMESTAMP;
  v_day_local TIMESTAMP;
  v_minute_of_day INT;
  v_slot_index INT;
  v_first_slot_start TIMESTAMPTZ;

  v_slot_start TIMESTAMPTZ;
  v_slot_end TIMESTAMPTZ;
  v_local_time TIME;
  v_order_count INT;
  v_remaining INT;
BEGIN
  SELECT
    slot_size_minutes,
    max_orders_per_slot,
    opening_time,
    closing_time
  INTO
    v_slot_size_minutes,
    v_max_orders_per_slot,
    v_opening_time,
    v_closing_time
  FROM public.stores
  WHERE id = p_store_id
    AND is_active = true;

  IF v_slot_size_minutes IS NULL THEN
    RAISE EXCEPTION 'Store not found or inactive';
  END IF;

  v_from_local := p_from AT TIME ZONE v_tz;
  v_day_local := date_trunc('day', v_from_local);
  v_minute_of_day := (EXTRACT(HOUR FROM v_from_local)::INT * 60) + (EXTRACT(MINUTE FROM v_from_local)::INT);
  v_slot_index := FLOOR(v_minute_of_day::NUMERIC / v_slot_size_minutes::NUMERIC)::INT;
  v_first_slot_start := (v_day_local + make_interval(mins => v_slot_index * v_slot_size_minutes)) AT TIME ZONE v_tz;

  FOR v_slot_start IN
    SELECT generate_series(
      v_first_slot_start,
      p_to,
      make_interval(mins => v_slot_size_minutes)
    )
  LOOP
    v_slot_end := v_slot_start + make_interval(mins => v_slot_size_minutes);
    v_local_time := (v_slot_start AT TIME ZONE v_tz)::TIME;

    -- UX: không trả về slot nằm trong quá khứ so với p_from.
    IF v_slot_start < p_from THEN
      CONTINUE;
    END IF;

    -- Only keep slots inside opening window for that day.
    IF v_local_time < v_opening_time OR v_local_time >= v_closing_time THEN
      CONTINUE;
    END IF;

    SELECT COUNT(*) INTO v_order_count
    FROM public.orders
    WHERE store_id = p_store_id
      AND pickup_at >= v_slot_start
      AND pickup_at < v_slot_end
      AND (
        status IN ('paid', 'confirmed')
        OR (status = 'pending' AND created_at >= (now() - INTERVAL '15 minutes'))
      );

    v_remaining := GREATEST(v_max_orders_per_slot - v_order_count, 0);
    IF v_remaining <= 0 THEN
      CONTINUE;
    END IF;

    slot_start := v_slot_start;
    slot_end := v_slot_end;
    
    -- Improved label format
    IF (v_slot_start AT TIME ZONE v_tz)::DATE = (p_from AT TIME ZONE v_tz)::DATE THEN
      slot_label := to_char(v_slot_start AT TIME ZONE v_tz, 'HH24:MI');
    ELSIF (v_slot_start AT TIME ZONE v_tz)::DATE = ((p_from AT TIME ZONE v_tz)::DATE + INTERVAL '1 day')::DATE THEN
      slot_label := 'Mai, ' || to_char(v_slot_start AT TIME ZONE v_tz, 'HH24:MI');
    ELSE
      slot_label := to_char(v_slot_start AT TIME ZONE v_tz, 'DD/MM HH24:MI');
    END IF;

    capacity_per_slot := v_max_orders_per_slot;
    order_count := v_order_count;
    remaining := v_remaining;
    RETURN NEXT;
  END LOOP;

  RETURN;
END;
$$;
