-- Update RPC: fetch menu items with rating aggregates for a store (single query)
-- Now includes nutrition_info and flash sale fields
DROP FUNCTION IF EXISTS public.get_store_menu_with_ratings(UUID);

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
  flash_sale_end_time TIMESTAMPTZ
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
    mi.is_flash_sale,
    mi.flash_sale_price,
    mi.flash_sale_end_time
  FROM public.menu_items mi
  LEFT JOIN public.menu_item_reviews r
    ON r.menu_item_id = mi.id
  WHERE mi.store_id = p_store_id
  GROUP BY mi.id
  ORDER BY mi.name;
$$;
