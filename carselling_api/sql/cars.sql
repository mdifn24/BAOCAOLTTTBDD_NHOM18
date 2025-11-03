-- Create the database
CREATE DATABASE IF NOT EXISTS car_selling;
USE car_selling;

-- Create makes table
CREATE TABLE makes (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(50) NOT NULL
);

-- Create models table
CREATE TABLE models (
    id INT PRIMARY KEY AUTO_INCREMENT,
    make_id INT,
    name VARCHAR(50) NOT NULL,
    FOREIGN KEY (make_id) REFERENCES makes(id)
);

-- Create showrooms table
CREATE TABLE showrooms (
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    address TEXT NOT NULL,
    phone VARCHAR(20) NOT NULL
);

-- Create cars table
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
    status ENUM('available', 'sold', 'pending_approval') DEFAULT 'available',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (make_id) REFERENCES makes(id),
    FOREIGN KEY (model_id) REFERENCES models(id),
    FOREIGN KEY (showroom_id) REFERENCES showrooms(id)
);

-- Create car_images table
CREATE TABLE car_images (
    id INT PRIMARY KEY AUTO_INCREMENT,
    car_id INT,
    image_url TEXT NOT NULL,
    is_thumbnail BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (car_id) REFERENCES cars(id)
);

-- Insert sample data
INSERT INTO makes (name) VALUES 
('Toyota'),
('Honda'),
('Mercedes-Benz'),
('BMW'),
('Lexus');

INSERT INTO models (make_id, name) VALUES
(1, 'Camry'),
(1, 'Corolla'),
(2, 'Civic'),
(2, 'CR-V'),
(3, 'C-Class'),
(3, 'E-Class'),
(4, '3 Series'),
(4, '5 Series'),
(5, 'RX'),
(5, 'ES');

INSERT INTO showrooms (name, address, phone) VALUES
('AutoMax Saigon', '123 Điện Biên Phủ, Quận 1, TP.HCM', '0901234567'),
('Car World', '456 Nguyễn Văn Linh, Quận 7, TP.HCM', '0909876543');

INSERT INTO cars (title, description, make_id, model_id, year, mileage, price, showroom_id) VALUES
('Toyota Camry 2.5Q 2020 Như Mới', 'Xe đẹp, một đời chủ, bảo dưỡng định kỳ tại hãng', 1, 1, 2020, 30000, 950000000, 1),
('Mercedes C300 AMG 2021 Chính Chủ', 'Xe nhập khẩu, full option, bảo hành hãng còn dài', 3, 5, 2021, 15000, 1850000000, 2);

INSERT INTO car_images (car_id, image_url, is_thumbnail) VALUES
(1, 'https://example.com/cars/camry1.jpg', TRUE),
(1, 'https://example.com/cars/camry2.jpg', FALSE),
(2, 'https://example.com/cars/merc1.jpg', TRUE),
(2, 'https://example.com/cars/merc2.jpg', FALSE);