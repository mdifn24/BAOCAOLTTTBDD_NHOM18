-- car_selling_backup.sql
-- Full schema and sample data for Car Selling project
-- Designed to be a ready-to-import backup/seed for the project (MySQL)
-- Run: mysql -u root -p < car_selling_backup.sql

DROP DATABASE IF EXISTS car_selling_backup;
CREATE DATABASE car_selling_backup CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE car_selling_backup;

-- Users and roles (for future admin/dev auth)
CREATE TABLE roles (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE users (
  id INT PRIMARY KEY AUTO_INCREMENT,
  role_id INT,
  username VARCHAR(100) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  email VARCHAR(150),
  full_name VARCHAR(150),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (role_id) REFERENCES roles(id) ON DELETE SET NULL
);

-- basic roles
INSERT INTO roles (name) VALUES ('admin'), ('user');

-- Makes and models
CREATE TABLE makes (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE models (
    id INT PRIMARY KEY AUTO_INCREMENT,
    make_id INT NOT NULL,
    name VARCHAR(100) NOT NULL,
    FOREIGN KEY (make_id) REFERENCES makes(id) ON DELETE CASCADE,
    UNIQUE KEY make_model_unique (make_id, name)
);

-- Showrooms
CREATE TABLE showrooms (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(150) NOT NULL,
    address TEXT,
    phone VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Cars table
CREATE TABLE cars (
    id INT PRIMARY KEY AUTO_INCREMENT,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    make_id INT,
    model_id INT,
    year INT NOT NULL,
    mileage INT NOT NULL,
    price DECIMAL(15,2) NOT NULL,
    showroom_id INT,
    status ENUM('available', 'sold', 'pending_approval', 'deleted') DEFAULT 'available',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (make_id) REFERENCES makes(id),
    FOREIGN KEY (model_id) REFERENCES models(id),
    FOREIGN KEY (showroom_id) REFERENCES showrooms(id)
);

-- Car images
CREATE TABLE car_images (
    id INT PRIMARY KEY AUTO_INCREMENT,
    car_id INT NOT NULL,
    image_url TEXT NOT NULL,
    is_thumbnail BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (car_id) REFERENCES cars(id) ON DELETE CASCADE
);

-- Indexes to improve query performance for typical filters
CREATE INDEX idx_cars_status ON cars(status);
CREATE INDEX idx_cars_make ON cars(make_id);
CREATE INDEX idx_cars_model ON cars(model_id);
CREATE INDEX idx_cars_showroom ON cars(showroom_id);

-- Sample data
INSERT INTO makes (name) VALUES ('Toyota'),('Honda'),('Mercedes-Benz'),('BMW'),('Lexus');

INSERT INTO models (make_id, name) VALUES
((SELECT id FROM makes WHERE name='Toyota'), 'Camry'),
((SELECT id FROM makes WHERE name='Toyota'), 'Corolla'),
((SELECT id FROM makes WHERE name='Honda'), 'Civic'),
((SELECT id FROM makes WHERE name='Honda'), 'CR-V'),
((SELECT id FROM makes WHERE name='Mercedes-Benz'), 'C-Class'),
((SELECT id FROM makes WHERE name='Mercedes-Benz'), 'E-Class'),
((SELECT id FROM makes WHERE name='BMW'), '3 Series'),
((SELECT id FROM makes WHERE name='BMW'), '5 Series'),
((SELECT id FROM makes WHERE name='Lexus'), 'RX'),
((SELECT id FROM makes WHERE name='Lexus'), 'ES');

INSERT INTO showrooms (name, address, phone) VALUES
('AutoMax Saigon', '123 Điện Biên Phủ, Quận 1, TP.HCM', '0901234567'),
('Car World', '456 Nguyễn Văn Linh, Quận 7, TP.HCM', '0909876543');

INSERT INTO cars (title, description, make_id, model_id, year, mileage, price, showroom_id) VALUES
('Toyota Camry 2.5Q 2020 Như Mới', 'Xe đẹp, một đời chủ, bảo dưỡng định kỳ tại hãng', (SELECT id FROM makes WHERE name='Toyota'), (SELECT id FROM models WHERE name='Camry' AND make_id=(SELECT id FROM makes WHERE name='Toyota')), 2020, 30000, 950000000, (SELECT id FROM showrooms WHERE name='AutoMax Saigon')),
('Mercedes E-Class 2021 Chính Chủ', 'Xe nhập khẩu, full option, bảo hành hãng còn dài', (SELECT id FROM makes WHERE name='Mercedes-Benz'), (SELECT id FROM models WHERE name='E-Class' AND make_id=(SELECT id FROM makes WHERE name='Mercedes-Benz')), 2021, 15000, 1850000000, (SELECT id FROM showrooms WHERE name='Car World'));

INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES
((SELECT id FROM cars WHERE title LIKE 'Toyota Camry%'), 'https://example.com/cars/camry1.jpg', TRUE),
((SELECT id FROM cars WHERE title LIKE 'Toyota Camry%'), 'https://example.com/cars/camry2.jpg', FALSE),
((SELECT id FROM cars WHERE title LIKE 'Mercedes E-Class%'), 'https://example.com/cars/merc1.jpg', TRUE);

-- Simple admin user seed (password_hash left empty - set manually later)
INSERT INTO users (role_id, username, password_hash, email, full_name) VALUES
((SELECT id FROM roles WHERE name='admin'), 'admin', '', 'admin@example.com', 'Administrator');

-- End of backup
