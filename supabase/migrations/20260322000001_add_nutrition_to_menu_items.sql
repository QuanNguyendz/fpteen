-- Add nutrition_info JSONB column to menu_items to cache AI results
ALTER TABLE public.menu_items ADD COLUMN IF NOT EXISTS nutrition_info JSONB;

-- Create an RPC to allow any authenticated user to save the cached nutrition AI data
-- This is necessary because menu_items RLS might prevent customers from updating it.
CREATE OR REPLACE FUNCTION public.save_menu_item_nutrition(
  p_item_id UUID,
  p_nutrition JSONB
)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  -- We allow any authenticated user to save this cache.
  -- The app ensures this is only called with verified AI results.
  UPDATE public.menu_items
  SET nutrition_info = p_nutrition
  WHERE id = p_item_id;
END;
$$;
