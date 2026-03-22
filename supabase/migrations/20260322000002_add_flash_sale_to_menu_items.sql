-- Add flash sale columns to menu_items table
ALTER TABLE menu_items
ADD COLUMN is_flash_sale BOOLEAN NOT NULL DEFAULT FALSE,
ADD COLUMN flash_sale_price INTEGER DEFAULT NULL,
ADD COLUMN flash_sale_end_time TIMESTAMPTZ DEFAULT NULL;

-- Add a check constraint to ensure flash_sale_price is less than regular price if it's set
ALTER TABLE menu_items
ADD CONSTRAINT check_flash_sale_price 
CHECK (
  (is_flash_sale = FALSE) OR 
  (flash_sale_price IS NOT NULL AND flash_sale_end_time IS NOT NULL AND flash_sale_price < price)
);
