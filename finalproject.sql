-- ecommerce_schema.sql
-- Drops existing database (if any) and creates a fresh schema for an e-commerce store
DROP DATABASE IF EXISTS ecommerce_store;
CREATE DATABASE ecommerce_store
  CHARACTER SET = utf8mb4
  COLLATE = utf8mb4_general_ci;
USE ecommerce_store;

-- ----------------------------------------------------------------
-- ENUM-like lookup tables (preferred for extensibility)
-- ----------------------------------------------------------------
CREATE TABLE payment_methods (
  payment_method_id SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  method_name VARCHAR(50) NOT NULL UNIQUE
) ENGINE=InnoDB;

INSERT INTO payment_methods (method_name) VALUES ('card'), ('paypal'), ('bank_transfer'), ('cash_on_delivery');

CREATE TABLE order_statuses (
  order_status_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  status_name VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

INSERT INTO order_statuses (status_name) VALUES ('pending'), ('paid'), ('processing'), ('shipped'), ('delivered'), ('cancelled'), ('refunded');

-- ----------------------------------------------------------------
-- Core tables
-- ----------------------------------------------------------------

-- Customers / Users
CREATE TABLE users (
  user_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  first_name VARCHAR(80) NOT NULL,
  last_name VARCHAR(80) NOT NULL,
  phone VARCHAR(30),
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT chk_email CHECK (email <> '')
) ENGINE=InnoDB;

-- Roles (for admins/customers segmentation)
CREATE TABLE roles (
  role_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  role_name VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

INSERT INTO roles (role_name) VALUES ('customer'), ('admin'), ('support');

CREATE TABLE user_roles (
  user_id INT UNSIGNED NOT NULL,
  role_id TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, role_id),
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Addresses (one user -> many addresses)
CREATE TABLE addresses (
  address_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  label VARCHAR(50) DEFAULT NULL, -- e.g., "Home", "Work"
  address_line1 VARCHAR(255) NOT NULL,
  address_line2 VARCHAR(255),
  city VARCHAR(100) NOT NULL,
  region VARCHAR(100),
  postal_code VARCHAR(30),
  country VARCHAR(100) NOT NULL,
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  INDEX idx_user_default (user_id, is_default)
) ENGINE=InnoDB;

-- Suppliers (for inventory/purchase orders)
CREATE TABLE suppliers (
  supplier_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  supplier_name VARCHAR(255) NOT NULL,
  contact_name VARCHAR(120),
  contact_email VARCHAR(255),
  contact_phone VARCHAR(50),
  address VARCHAR(255),
  UNIQUE KEY ux_supplier_name (supplier_name)
) ENGINE=InnoDB;

-- Categories (hierarchical: parent_id nullable)
CREATE TABLE categories (
  category_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  slug VARCHAR(120) NOT NULL UNIQUE,
  parent_id INT UNSIGNED DEFAULT NULL,
  description TEXT,
  FOREIGN KEY (parent_id) REFERENCES categories(category_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Products
CREATE TABLE products (
  product_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  sku VARCHAR(100) NOT NULL UNIQUE,
  name VARCHAR(255) NOT NULL,
  description TEXT,
  price DECIMAL(10,2) NOT NULL CHECK (price >= 0),
  weight_kg DECIMAL(8,3) DEFAULT NULL CHECK (weight_kg >= 0),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Product <-> Category (many-to-many)
CREATE TABLE product_categories (
  product_id BIGINT UNSIGNED NOT NULL,
  category_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (product_id, category_id),
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Product images (one product -> many images)
CREATE TABLE product_images (
  image_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT UNSIGNED NOT NULL,
  url VARCHAR(1024) NOT NULL,
  alt_text VARCHAR(255),
  sort_order INT UNSIGNED NOT NULL DEFAULT 0,
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
  INDEX idx_product_primary (product_id, is_primary)
) ENGINE=InnoDB;

-- Inventory (keeps current stock per product, per supplier optional)
CREATE TABLE inventory (
  inventory_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT UNSIGNED NOT NULL,
  supplier_id INT UNSIGNED DEFAULT NULL,
  quantity INT NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  reserved INT NOT NULL DEFAULT 0 CHECK (reserved >= 0),
  last_restocked DATETIME,
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id) ON DELETE SET NULL ON UPDATE CASCADE,
  UNIQUE KEY ux_product_supplier (product_id, supplier_id)
) ENGINE=InnoDB;

-- Tags (many-to-many)
CREATE TABLE tags (
  tag_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(80) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE product_tags (
  product_id BIGINT UNSIGNED NOT NULL,
  tag_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (product_id, tag_id),
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (tag_id) REFERENCES tags(tag_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Reviews (one user can review product once)
CREATE TABLE reviews (
  review_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  product_id BIGINT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
  title VARCHAR(255),
  body TEXT,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY ux_product_user (product_id, user_id),
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Orders
CREATE TABLE orders (
  order_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  billing_address_id INT UNSIGNED NOT NULL,
  shipping_address_id INT UNSIGNED NOT NULL,
  order_status_id TINYINT UNSIGNED NOT NULL DEFAULT 1,
  payment_method_id SMALLINT UNSIGNED DEFAULT NULL,
  subtotal DECIMAL(12,2) NOT NULL CHECK (subtotal >= 0),
  shipping DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (shipping >= 0),
  tax DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (tax >= 0),
  total DECIMAL(12,2) NOT NULL CHECK (total >= 0),
  placed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE SET NULL ON UPDATE CASCADE,
  FOREIGN KEY (billing_address_id) REFERENCES addresses(address_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (shipping_address_id) REFERENCES addresses(address_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (order_status_id) REFERENCES order_statuses(order_status_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (payment_method_id) REFERENCES payment_methods(payment_method_id) ON DELETE SET NULL ON UPDATE CASCADE,
  INDEX idx_user_placed (user_id, placed_at)
) ENGINE=InnoDB;

-- Order items (one order -> many items)
CREATE TABLE order_items (
  order_item_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  sku VARCHAR(100) NOT NULL,
  product_name VARCHAR(255) NOT NULL,
  unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
  quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
  item_total DECIMAL(12,2) NOT NULL CHECK (item_total >= 0),
  FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Payments (one order may have multiple payment attempts/records)
CREATE TABLE payments (
  payment_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  order_id BIGINT UNSIGNED NOT NULL,
  payment_method_id SMALLINT UNSIGNED NOT NULL,
  amount DECIMAL(12,2) NOT NULL CHECK (amount >= 0),
  provider_transaction_id VARCHAR(255),
  status VARCHAR(50) NOT NULL,
  paid_at DATETIME,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (payment_method_id) REFERENCES payment_methods(payment_method_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  INDEX idx_payment_order (order_id, created_at)
) ENGINE=InnoDB;

-- Shopping cart (transient user cart)
CREATE TABLE carts (
  cart_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  UNIQUE KEY ux_user_cart (user_id)
) ENGINE=InnoDB;

CREATE TABLE cart_items (
  cart_item_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  cart_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
  added_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (cart_id) REFERENCES carts(cart_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  UNIQUE KEY ux_cart_product (cart_id, product_id)
) ENGINE=InnoDB;

-- Purchase Orders (to restock inventory)
CREATE TABLE purchase_orders (
  po_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  supplier_id INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expected_arrival DATE,
  status VARCHAR(30) NOT NULL DEFAULT 'ordered',
  FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE purchase_order_items (
  poi_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  po_id BIGINT UNSIGNED NOT NULL,
  product_id BIGINT UNSIGNED NOT NULL,
  unit_cost DECIMAL(10,2) NOT NULL CHECK (unit_cost >= 0),
  quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
  FOREIGN KEY (po_id) REFERENCES purchase_orders(po_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Audit / Activity log (simple)
CREATE TABLE activity_logs (
  log_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED,
  action VARCHAR(150) NOT NULL,
  meta JSON,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Fulltext index example on product name & description (MySQL 8+ supports InnoDB fulltext)
ALTER TABLE products ADD FULLTEXT KEY ft_products_name_desc (name, description);

-- ----------------------------------------------------------------
-- Sample constraints & useful indexes summary
-- ----------------------------------------------------------------
-- Ensure referential integrity and useful composite indexes are already created above.
-- Add any additional indexes to speed common queries:
CREATE INDEX idx_products_active_price ON products (active, price);

-- ----------------------------------------------------------------
-- Example seed data (small)
-- ----------------------------------------------------------------
INSERT INTO categories (name, slug) VALUES ('Electronics','electronics'), ('Clothing','clothing'), ('Home & Kitchen','home-kitchen');

INSERT INTO suppliers (supplier_name, contact_email) VALUES ('Acme Supplies', 'supplies@acme.example'), ('Global Distributors', 'contact@global.example');

INSERT INTO products (sku, name, description, price) VALUES
('SKU-1001','Wireless Headphones','Over-ear, noise-cancelling headphones', 129.99),
('SKU-1002','Bluetooth Speaker','Portable speaker with 12h battery', 49.99),
('SKU-2001','Classic T-Shirt','100% cotton t-shirt', 19.50);

INSERT INTO product_categories (product_id, category_id)
SELECT p.product_id, c.category_id FROM products p JOIN categories c ON c.slug = 'electronics' WHERE p.sku IN ('SKU-1001','SKU-1002');

INSERT INTO product_categories (product_id, category_id)
SELECT p.product_id, c.category_id FROM products p JOIN categories c ON c.slug = 'clothing' WHERE p.sku = 'SKU-2001';

INSERT INTO inventory (product_id, supplier_id, quantity, reserved) VALUES
( (SELECT product_id FROM products WHERE sku='SKU-1001'), 1, 25, 0),
( (SELECT product_id FROM products WHERE sku='SKU-1002'), 1, 50, 0),
( (SELECT product_id FROM products WHERE sku='SKU-2001'), 2, 200, 0);

-- ----------------------------------------------------------------
-- Notes:
-- - Use transactions when performing order placement: decrement inventory.quantity (and/or increment reserved),
--   create order, create order_items, create payment record, then commit.
-- - ON DELETE/ON UPDATE rules are chosen to protect historical order data while allowing cascade deletes where appropriate.
-- - This schema is intentionally normalized but practical for e-commerce needs.
-- ----------------------------------------------------------------
