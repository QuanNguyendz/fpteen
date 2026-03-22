-- Add flash_sale_quantity to menu_items
ALTER TABLE public.menu_items ADD COLUMN IF NOT EXISTS flash_sale_quantity INTEGER DEFAULT NULL;

-- Drop the existing function because we are changing its return type structure!
DROP FUNCTION IF EXISTS public.get_store_menu_with_ratings(UUID);

-- Update RPC to return dynamic is_flash_sale based on end_time and quantity
CREATE OR REPLACE FUNCTION public.get_store_menu_with_ratings(p_store_id UUID)
RETURNS TABLE (
  id UUID,
  store_id UUID,
  category_id UUID,
  name TEXT,
  description TEXT,
  price BIGINT,
  image_url TEXT,
  is_available BOOLEAN,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ,
  avg_rating DOUBLE PRECISION,
  rating_count BIGINT,
  nutrition_info JSONB,
  is_flash_sale BOOLEAN,
  flash_sale_price INTEGER,
  flash_sale_end_time TIMESTAMPTZ,
  flash_sale_quantity INTEGER
) LANGUAGE sql STABLE AS $$
  SELECT
    mi.id,
    mi.store_id,
    mi.category_id,
    mi.name,
    mi.description,
    mi.price,
    mi.image_url,
    mi.is_available,
    mi.created_at,
    mi.updated_at,
    COALESCE(AVG(r.rating)::double precision, 0) AS avg_rating,
    COUNT(r.id) AS rating_count,
    mi.nutrition_info,
    CASE 
      WHEN mi.is_flash_sale = true 
           AND mi.flash_sale_end_time > now() 
           AND (mi.flash_sale_quantity IS NULL OR mi.flash_sale_quantity > 0)
      THEN true 
      ELSE false 
    END AS is_flash_sale,
    mi.flash_sale_price,
    mi.flash_sale_end_time,
    mi.flash_sale_quantity
  FROM public.menu_items mi
  LEFT JOIN public.menu_item_reviews r
    ON r.menu_item_id = mi.id
  WHERE mi.store_id = p_store_id
  GROUP BY mi.id
  ORDER BY mi.name;
$$;


-- Update create_order_with_items_and_pickup to handle flash sale prices and decrement quantity
CREATE OR REPLACE FUNCTION public.create_order_with_items_and_pickup(
  p_store_id UUID,
  p_items JSONB,
  p_note TEXT DEFAULT NULL,
  p_pickup_at_requested TIMESTAMPTZ DEFAULT NULL
)
RETURNS TABLE (
  order_id UUID,
  assigned_pickup_at TIMESTAMPTZ,
  rescheduled BOOLEAN
)
LANGUAGE plpgsql SECURITY DEFINER AS $$
DECLARE
  v_order_id UUID;
  v_total BIGINT := 0;
  v_caller_role TEXT;
  v_item JSONB;
  
  v_slot_size_minutes INT;
  v_max_orders_per_slot INT;
  v_opening_time TIME;
  v_closing_time TIME;
  v_tz TEXT := 'Asia/Ho_Chi_Minh';

  v_req_pickup_at TIMESTAMPTZ;
  v_candidate_start TIMESTAMPTZ;
  v_slot_start TIMESTAMPTZ;
  v_slot_end TIMESTAMPTZ;

  v_assigned_pickup_at TIMESTAMPTZ;
  v_rescheduled BOOLEAN := false;

  v_order_count INT;
  v_pending_active_window INTERVAL := INTERVAL '15 minutes';

  v_from_local TIMESTAMP;
  v_day_local TIMESTAMP;
  v_minute_of_day INT;
  v_slot_index INT;

  v_horizon INTERVAL := INTERVAL '24 hours';
BEGIN
  SELECT role INTO v_caller_role FROM public.users WHERE id = auth.uid();
  IF v_caller_role IS NULL OR v_caller_role != 'customer' THEN
    RAISE EXCEPTION 'Only customers can place orders';
  END IF;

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

  v_req_pickup_at := COALESCE(p_pickup_at_requested, now());

  -- Candidate start calculation
  v_from_local := v_req_pickup_at AT TIME ZONE v_tz;
  v_day_local := date_trunc('day', v_from_local);
  v_minute_of_day := (EXTRACT(HOUR FROM v_from_local)::INT * 60) + (EXTRACT(MINUTE FROM v_from_local)::INT);
  v_slot_index := FLOOR(v_minute_of_day::NUMERIC / v_slot_size_minutes::NUMERIC)::INT;

  v_candidate_start :=
    ((v_day_local + make_interval(mins => v_slot_index * v_slot_size_minutes)) AT TIME ZONE v_tz);

  IF v_candidate_start < v_req_pickup_at THEN
    v_candidate_start := v_candidate_start + make_interval(mins => v_slot_size_minutes);
  END IF;

  WHILE v_candidate_start < now() LOOP
    v_candidate_start := v_candidate_start + make_interval(mins => v_slot_size_minutes);
  END LOOP;

  -- Calculate total using correct flash sale logic
  SELECT COALESCE(SUM(
    CASE 
      WHEN mi.is_flash_sale = true 
           AND mi.flash_sale_end_time > now() 
           AND (mi.flash_sale_quantity IS NULL OR mi.flash_sale_quantity > 0)
      THEN mi.flash_sale_price * (item->>'quantity')::INTEGER
      ELSE mi.price * (item->>'quantity')::INTEGER
    END
  ), 0)
  INTO v_total
  FROM jsonb_array_elements(p_items) AS item
  JOIN public.menu_items mi ON mi.id = (item->>'menu_item_id')::UUID
  WHERE mi.store_id = p_store_id AND mi.is_available = true;

  IF v_total = 0 THEN
    RAISE EXCEPTION 'No valid available items in order';
  END IF;

  -- Search next slots
  v_slot_start := v_candidate_start;
  v_assigned_pickup_at := NULL;

  FOR i IN 0..240 LOOP
    v_slot_start := v_candidate_start + (i * make_interval(mins => v_slot_size_minutes));
    v_slot_end := v_slot_start + make_interval(mins => v_slot_size_minutes);

    IF v_slot_start > (now() + v_horizon) THEN
      EXIT;
    END IF;

    IF (v_slot_start AT TIME ZONE v_tz)::TIME < v_opening_time
       OR (v_slot_start AT TIME ZONE v_tz)::TIME >= v_closing_time THEN
      CONTINUE;
    END IF;

    SELECT COUNT(*) INTO v_order_count
    FROM public.orders
    WHERE store_id = p_store_id
      AND pickup_at >= v_slot_start
      AND pickup_at < v_slot_end
      AND (
        status IN ('paid', 'confirmed')
        OR (status = 'pending' AND created_at >= (now() - v_pending_active_window))
      );

    IF v_order_count < v_max_orders_per_slot THEN
      v_assigned_pickup_at := v_slot_start;
      EXIT;
    END IF;
  END LOOP;

  IF v_assigned_pickup_at IS NULL THEN
    RAISE EXCEPTION 'No available pickup slots within horizon';
  END IF;

  v_rescheduled := (p_pickup_at_requested IS NOT NULL) AND (v_assigned_pickup_at <> v_candidate_start);

  -- Insert order
  INSERT INTO public.orders (store_id, customer_id, total_amount, note, pickup_at)
  VALUES (p_store_id, auth.uid(), v_total, p_note, v_assigned_pickup_at)
  RETURNING id INTO v_order_id;

  -- Insert items and decrement flash sale quantities
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    -- Insert order item
    INSERT INTO public.order_items (order_id, menu_item_id, quantity, unit_price)
    SELECT
      v_order_id,
      (v_item->>'menu_item_id')::UUID,
      (v_item->>'quantity')::INTEGER,
      CASE 
        WHEN mi.is_flash_sale = true 
             AND mi.flash_sale_end_time > now() 
             AND (mi.flash_sale_quantity IS NULL OR mi.flash_sale_quantity > 0)
        THEN mi.flash_sale_price
        ELSE mi.price
      END
    FROM public.menu_items mi
    WHERE mi.id = (v_item->>'menu_item_id')::UUID;

    -- Decrement stock if applicable
    UPDATE public.menu_items
    SET flash_sale_quantity = GREATEST(0, flash_sale_quantity - (v_item->>'quantity')::INTEGER)
    WHERE id = (v_item->>'menu_item_id')::UUID 
      AND is_flash_sale = true 
      AND flash_sale_quantity IS NOT NULL;
  END LOOP;

  order_id := v_order_id;
  assigned_pickup_at := v_assigned_pickup_at;
  rescheduled := v_rescheduled;
  RETURN NEXT;
END;
$$;
