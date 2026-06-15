-- ============================================================
-- ПОЛНЫЙ SQL СКРИПТ ДЛЯ СОЗДАНИЯ БАЗЫ ДАННЫХ АВТОСЕРВИСА
-- Версия: 4.0 (ФИНАЛЬНАЯ ДЛЯ ДИПЛОМА)
-- ============================================================

-- Удаляем базу, если она существует
DROP DATABASE IF EXISTS auto_service_db;

-- Создаём базу данных
CREATE DATABASE auto_service_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE auto_service_db;

-- Отключаем проверку внешних ключей
SET FOREIGN_KEY_CHECKS = 0;
SET SESSION sql_mode = '';

-- ============================================================
-- 1. СОЗДАНИЕ ТАБЛИЦ
-- ============================================================

-- 1.1 Пользователи
CREATE TABLE IF NOT EXISTS users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role ENUM('admin', 'manager', 'master', 'cashier') NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(100),
    phone VARCHAR(20),
    is_active BOOLEAN DEFAULT TRUE,
    last_login TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 1.2 Клиенты
CREATE TABLE IF NOT EXISTS clients (
    id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    email VARCHAR(100),
    address TEXT,
    created_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 1.3 Услуги
CREATE TABLE IF NOT EXISTS services (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    price DECIMAL(10,2),
    duration INT,
    category VARCHAR(100)
);

-- 1.4 Права доступа
CREATE TABLE IF NOT EXISTS permissions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    role VARCHAR(20) NOT NULL,
    permission VARCHAR(100) NOT NULL,
    UNIQUE KEY unique_role_permission (role, permission)
);

-- 1.5 Автомобили клиентов
CREATE TABLE IF NOT EXISTS client_cars (
    id INT AUTO_INCREMENT PRIMARY KEY,
    client_id INT NOT NULL,
    brand VARCHAR(50),
    model VARCHAR(50),
    year INT,
    license_plate VARCHAR(20),
    vin VARCHAR(50),
    color VARCHAR(30),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE
);

-- 1.6 Заказы
CREATE TABLE IF NOT EXISTS orders (
    id INT AUTO_INCREMENT PRIMARY KEY,
    client_id INT,
    service_id INT,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(50) DEFAULT 'В работе',
    total_amount DECIMAL(10,2),
    notes TEXT,
    FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE SET NULL,
    FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE SET NULL
);

-- 1.7 Финансовые транзакции
CREATE TABLE IF NOT EXISTS financial_transactions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_date DATE NOT NULL,
    transaction_type ENUM('income', 'expense') NOT NULL,
    category VARCHAR(100),
    amount DECIMAL(10,2) NOT NULL,
    payment_method VARCHAR(50) DEFAULT 'cash',
    description TEXT,
    client_id INT,
    order_id INT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE SET NULL,
    FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE SET NULL
);

-- 1.8 История обслуживания
CREATE TABLE IF NOT EXISTS service_history (
    id INT AUTO_INCREMENT PRIMARY KEY,
    car_id INT NOT NULL,
    order_id INT NULL,
    service_date DATE NOT NULL,
    service_type VARCHAR(100),
    mileage INT,
    next_mileage INT DEFAULT NULL,
    cost DECIMAL(10,2),
    master_name VARCHAR(100),
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (car_id) REFERENCES client_cars(id) ON DELETE CASCADE,
    FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE SET NULL
);

-- 1.9 Записи клиентов
CREATE TABLE IF NOT EXISTS appointments (
    id INT AUTO_INCREMENT PRIMARY KEY,
    client_id INT NOT NULL,
    car_id INT,
    service_id INT NOT NULL,
    appointment_date DATE NOT NULL,
    appointment_time TIME NOT NULL,
    master_name VARCHAR(100),
    status ENUM('pending', 'confirmed', 'completed', 'cancelled') DEFAULT 'pending',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE,
    FOREIGN KEY (car_id) REFERENCES client_cars(id) ON DELETE SET NULL,
    FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE
);

-- 1.10 Смены
CREATE TABLE IF NOT EXISTS shifts (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    username VARCHAR(50),
    full_name VARCHAR(100),
    role VARCHAR(20),
    shift_start DATETIME NOT NULL,
    shift_end DATETIME,
    duration_minutes INT,
    status ENUM('active', 'closed') DEFAULT 'active',
    start_note TEXT,
    end_note TEXT,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- 1.11 Активная смена
CREATE TABLE IF NOT EXISTS active_shift (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL UNIQUE,
    shift_id INT,
    start_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    note TEXT,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (shift_id) REFERENCES shifts(id) ON DELETE SET NULL
);

-- 1.12 Аудит действий
CREATE TABLE IF NOT EXISTS audit_log (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    username VARCHAR(50),
    user_role VARCHAR(20),
    action_type VARCHAR(50),
    entity_type VARCHAR(50),
    entity_id INT,
    details TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL
);

-- ============================================================
-- 2. ИНДЕКСЫ
-- ============================================================

CREATE INDEX idx_orders_client_id ON orders(client_id);
CREATE INDEX idx_orders_service_id ON orders(service_id);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_order_date ON orders(order_date);
CREATE INDEX idx_clients_phone ON clients(phone);
CREATE INDEX idx_client_cars_client_id ON client_cars(client_id);
CREATE INDEX idx_service_history_car_id ON service_history(car_id);
CREATE INDEX idx_financial_date ON financial_transactions(transaction_date);
CREATE INDEX idx_shifts_user_id ON shifts(user_id);
CREATE INDEX idx_audit_log_user ON audit_log(user_id);
CREATE INDEX idx_audit_log_created ON audit_log(created_at);

-- ============================================================
-- 3. ПОЛЬЗОВАТЕЛИ (4 основных + мастеры)
-- ============================================================

INSERT INTO users (username, password_hash, role, full_name, email, phone, is_active) VALUES
('admin', '240be518fabd2724ddb6f04eeb1da5967448d7e831c08c8fa822809f74c720a9', 'admin', 'Администратор Системы', 'admin@auto.ru', '+7 999 111-22-33', TRUE),
('manager', '8c6976e5b5410415bde908bd4dee15dfb167a9c873fc4bb8a81f6f2ab448a918', 'manager', 'Иван Петров', 'manager@auto.ru', '+7 999 222-33-44', TRUE),
('master', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', 'master', 'Сергей Иванов', 'master@auto.ru', '+7 999 333-44-55', TRUE),
('cashier', '8d969eef6ecad3c29a3a629280e686cf0c3f5d5a86aff3ca12020c923adc6c92', 'cashier', 'Елена Кузнецова', 'cashier@auto.ru', '+7 999 444-55-66', TRUE);

-- ============================================================
-- 4. ПРАВА ДОСТУПА
-- ============================================================

INSERT INTO permissions (role, permission) VALUES
('admin', 'view_clients'), ('admin', 'edit_clients'), ('admin', 'delete_clients'),
('admin', 'view_services'), ('admin', 'edit_services'), ('admin', 'delete_services'),
('admin', 'view_orders'), ('admin', 'edit_orders'), ('admin', 'delete_orders'),
('admin', 'view_finance'), ('admin', 'edit_finance'),
('admin', 'view_reports'), ('admin', 'export_reports'),
('admin', 'manage_users'), ('admin', 'view_logs'),
('manager', 'view_clients'), ('manager', 'edit_clients'),
('manager', 'view_services'), ('manager', 'edit_services'),
('manager', 'view_orders'), ('manager', 'edit_orders'),
('manager', 'view_finance'), ('manager', 'view_reports'),
('manager', 'export_reports'),
('master', 'view_clients'), ('master', 'view_services'),
('master', 'view_orders'), ('master', 'edit_orders'),
('cashier', 'view_clients'), ('cashier', 'view_orders'),
('cashier', 'view_finance'), ('cashier', 'edit_finance');

-- ============================================================
-- 5. КЛИЕНТЫ (70 ШТУК)
-- ============================================================

INSERT INTO clients (first_name, last_name, phone, email, address, created_date) VALUES
('Александр', 'Иванов', '+7 999 123-45-67', 'alex.ivanov@mail.ru', 'г. Москва, ул. Ленина, 10', '2023-01-15 10:30:00'),
('Дмитрий', 'Петров', '+7 999 234-56-78', 'dmitry.petrov@yandex.ru', 'г. Санкт-Петербург, пр. Невский, 25', '2023-01-20 14:15:00'),
('Максим', 'Сидоров', '+7 999 345-67-89', 'max.sidorov@gmail.com', 'г. Новосибирск, ул. Советская, 5', '2023-02-05 09:45:00'),
('Сергей', 'Смирнов', '+7 999 456-78-90', 'sergey.smirnov@bk.ru', 'г. Екатеринбург, ул. Мира, 15', '2023-02-18 16:20:00'),
('Андрей', 'Кузнецов', '+7 999 567-89-01', 'andrey.kuznetsov@mail.ru', 'г. Казань, ул. Гагарина, 8', '2023-03-10 11:00:00'),
('Алексей', 'Попов', '+7 999 678-90-12', 'alexey.popov@yandex.ru', 'г. Нижний Новгород, ул. Пушкина, 12', '2023-03-22 13:30:00'),
('Иван', 'Васильев', '+7 999 789-01-23', 'ivan.vasiliev@mail.ru', 'г. Челябинск, ул. Центральная, 20', '2023-04-05 15:45:00'),
('Михаил', 'Соколов', '+7 999 890-12-34', 'mikhail.sokolov@gmail.com', 'г. Самара, ул. Молодежная, 3', '2023-04-18 10:15:00'),
('Евгений', 'Михайлов', '+7 999 901-23-45', 'evgeny.mikhailov@bk.ru', 'г. Омск, ул. Строителей, 7', '2023-05-02 14:30:00'),
('Владимир', 'Новиков', '+7 999 012-34-56', 'vladimir.novikov@mail.ru', 'г. Ростов-на-Дону, ул. Заводская, 14', '2023-05-15 09:00:00'),
('Николай', 'Федоров', '+7 999 123-34-56', 'nikolay.fedorov@yandex.ru', 'г. Уфа, ул. Ленина, 22', '2023-06-08 17:00:00'),
('Павел', 'Морозов', '+7 999 234-45-67', 'pavel.morozov@gmail.com', 'г. Красноярск, ул. Мира, 9', '2023-06-20 12:30:00'),
('Роман', 'Волков', '+7 999 345-56-78', 'roman.volkov@bk.ru', 'г. Пермь, ул. Гагарина, 16', '2023-07-03 11:15:00'),
('Артем', 'Алексеев', '+7 999 456-67-89', 'artem.alekseev@mail.ru', 'г. Воронеж, ул. Пушкина, 30', '2023-07-18 14:45:00'),
('Даниил', 'Лебедев', '+7 999 567-78-90', 'daniil.lebedev@yandex.ru', 'г. Волгоград, ул. Центральная, 11', '2023-08-05 09:30:00'),
('Елена', 'Козлова', '+7 999 678-89-01', 'elena.kozlova@gmail.com', 'г. Краснодар, ул. Молодежная, 4', '2023-08-22 16:00:00'),
('Ольга', 'Егорова', '+7 999 789-90-12', 'olga.egorova@bk.ru', 'г. Саратов, ул. Строителей, 18', '2023-09-10 10:45:00'),
('Мария', 'Павлова', '+7 999 890-01-23', 'maria.pavlova@mail.ru', 'г. Тюмень, ул. Заводская, 6', '2023-09-25 13:15:00'),
('Анна', 'Семенова', '+7 999 901-12-34', 'anna.semenova@yandex.ru', 'г. Ижевск, ул. Ленина, 13', '2023-10-08 15:30:00'),
('Татьяна', 'Голубева', '+7 999 012-23-45', 'tatiana.golubeva@gmail.com', 'г. Барнаул, ул. Мира, 21', '2023-10-20 11:00:00'),
('Виктор', 'Тарасов', '+7 999 123-56-78', 'victor.tarasov@mail.ru', 'г. Иркутск, ул. Байкальская, 15', '2023-11-05 14:00:00'),
('Наталья', 'Морозова', '+7 999 234-67-89', 'natalia.morozova@yandex.ru', 'г. Владивосток, ул. Светланская, 33', '2023-11-18 09:45:00'),
('Григорий', 'Белов', '+7 999 345-78-90', 'grigory.belov@gmail.com', 'г. Хабаровск, ул. Муравьева-Амурского, 7', '2023-12-02 16:30:00'),
('Дарья', 'Соколова', '+7 999 456-89-01', 'darya.sokolova@bk.ru', 'г. Ярославль, ул. Свободы, 12', '2023-12-15 10:15:00'),
('Антон', 'Крылов', '+7 999 567-90-12', 'anton.krylov@mail.ru', 'г. Томск, пр. Ленина, 45', '2024-01-10 13:00:00'),
('Ксения', 'Орлова', '+7 999 678-01-23', 'ksenia.orlova@yandex.ru', 'г. Кемерово, ул. Весенняя, 8', '2024-01-22 11:30:00'),
('Максим', 'Соловьев', '+7 999 789-12-34', 'maxim.soloviev@gmail.com', 'г. Новокузнецк, ул. Металлургов, 21', '2024-02-05 15:45:00'),
('Юлия', 'Зайцева', '+7 999 890-23-45', 'yulia.zaitseva@bk.ru', 'г. Чита, ул. Ленинградская, 4', '2024-02-18 09:00:00'),
('Владислав', 'Егоров', '+7 999 901-34-56', 'vladislav.egorov@mail.ru', 'г. Набережные Челны, пр. Мира, 56', '2024-03-03 14:15:00'),
('Надежда', 'Богданова', '+7 999 012-45-67', 'nadezhda.bogdanova@yandex.ru', 'г. Ульяновск, ул. Гончарова, 23', '2024-03-15 10:30:00'),
('Илья', 'Коновалов', '+7 999 123-67-89', 'ilya.konovalov@gmail.com', 'г. Астрахань, ул. Боевая, 9', '2024-04-02 16:00:00'),
('Алина', 'Суворова', '+7 999 234-78-90', 'alina.suvorova@bk.ru', 'г. Пенза, ул. Московская, 34', '2024-04-18 12:45:00'),
('Арсений', 'Горбунов', '+7 999 345-89-01', 'arseny.gorbunov@mail.ru', 'г. Липецк, ул. Советская, 11', '2024-05-05 09:30:00'),
('Екатерина', 'Григорьева', '+7 999 456-90-12', 'ekaterina.grigorieva@yandex.ru', 'г. Киров, ул. Карла Маркса, 7', '2024-05-20 14:00:00'),
('Сергей', 'Баранов', '+7 999 567-01-23', 'sergey.baranov@gmail.com', 'г. Смоленск, ул. Большая Советская, 15', '2024-06-08 11:15:00'),
('Анжелика', 'Кузьмина', '+7 999 678-12-34', 'anzhelika.kuzmina@bk.ru', 'г. Брянск, пр. Ленина, 27', '2024-06-22 15:30:00'),
('Тимофей', 'Фомин', '+7 999 789-23-45', 'timofey.fomin@mail.ru', 'г. Иваново, ул. Калинина, 4', '2024-07-03 10:45:00'),
('Вера', 'Тихонова', '+7 999 890-34-56', 'vera.tihonova@yandex.ru', 'г. Тверь, ул. Трехсвятская, 18', '2024-07-15 13:00:00'),
('Олег', 'Николаев', '+7 999 901-45-67', 'oleg.nikolaev@gmail.com', 'г. Ставрополь, пр. Карла Маркса, 31', '2024-08-02 09:15:00'),
('Маргарита', 'Андреева', '+7 999 012-56-78', 'margarita.andreeva@bk.ru', 'г. Севастополь, пр. Нахимова, 12', '2024-08-18 16:30:00'),
('Егор', 'Макаров', '+7 999 123-78-90', 'egor.makarov@mail.ru', 'г. Симферополь, ул. Пушкина, 22', '2024-09-05 11:00:00'),
('Светлана', 'Лазарева', '+7 999 234-89-01', 'svetlana.lazareva@yandex.ru', 'г. Якутск, ул. Лермонтова, 5', '2024-09-20 14:30:00'),
('Денис', 'Чернов', '+7 999 345-90-12', 'denis.chernov@gmail.com', 'г. Магадан, ул. Портовая, 8', '2024-10-02 10:00:00'),
('Полина', 'Семенова', '+7 999 456-01-23', 'polina.semenova@bk.ru', 'г. Петропавловск-Камчатский, ул. Ленинская, 23', '2024-10-15 15:45:00'),
('Никита', 'Евсеев', '+7 999 567-12-34', 'nikita.evseev@mail.ru', 'г. Южно-Сахалинск, пр. Мира, 14', '2024-11-01 09:30:00'),
('Любовь', 'Киселева', '+7 999 678-23-45', 'lyubov.kiseleva@yandex.ru', 'г. Владимир, ул. Дворянская, 7', '2024-11-15 12:00:00'),
('Руслан', 'Борисов', '+7 999 789-34-56', 'ruslan.borisov@gmail.com', 'г. Калуга, ул. Ленина, 48', '2024-12-02 16:15:00'),
('Инна', 'Абрамова', '+7 999 890-45-67', 'inna.abramova@bk.ru', 'г. Кострома, ул. Советская, 11', '2024-12-18 10:45:00'),
('Вадим', 'Мельников', '+7 999 901-56-78', 'vadim.melnikov@mail.ru', 'г. Псков, ул. Пушкина, 19', '2025-01-08 13:30:00'),
('Алла', 'Федорова', '+7 999 012-67-89', 'alla.fedorova@yandex.ru', 'г. Рязань, ул. Есенина, 5', '2025-01-22 11:15:00'),
('Кирилл', 'Воробьев', '+7 999 123-89-01', 'kirill.vorobiev@gmail.com', 'г. Тамбов, ул. Интернациональная, 34', '2025-02-05 14:45:00'),
('Алина', 'Осипова', '+7 999 234-90-12', 'alina.osipova@bk.ru', 'г. Курск, ул. Ленина, 56', '2025-02-18 09:00:00'),
('Станислав', 'Жуков', '+7 999 345-01-23', 'stanislav.zhukov@mail.ru', 'г. Белгород, пр. Богдана Хмельницкого, 23', '2025-03-03 15:30:00'),
('Жанна', 'Дмитриева', '+7 999 456-12-34', 'zhanna.dmitrieva@yandex.ru', 'г. Орёл, ул. Московская, 8', '2025-03-15 10:15:00'),
('Леонид', 'Захаров', '+7 999 567-23-45', 'leonid.zakharov@gmail.com', 'г. Мурманск, пр. Ленина, 67', '2025-04-02 13:45:00'),
('Валентина', 'Данилова', '+7 999 678-34-56', 'valentina.danilova@bk.ru', 'г. Архангельск, ул. Троицкая, 12', '2025-04-18 16:00:00'),
('Филипп', 'Степанов', '+7 999 789-45-67', 'philipp.stepanov@mail.ru', 'г. Вологда, ул. Октябрьская, 33', '2025-05-05 09:30:00'),
('Тамара', 'Сорокина', '+7 999 890-56-78', 'tamara.sorokina@yandex.ru', 'г. Череповец, ул. Сталеваров, 15', '2025-05-20 12:00:00'),
('Сергей', 'Крюков', '+7 999 901-67-89', 'sergey.kryukov@gmail.com', 'г. Петрозаводск, ул. Ленина, 21', '2025-06-08 14:30:00'),
('Надежда', 'Алексеева', '+7 999 012-78-90', 'nadezhda.alekseeva@bk.ru', 'г. Йошкар-Ола, ул. Комсомольская, 5', '2025-06-22 11:45:00'),
('Роман', 'Калинин', '+7 999 123-90-12', 'roman.kalinin@mail.ru', 'г. Саранск, ул. Богдана Хмельницкого, 17', '2025-07-03 15:15:00'),
('Лариса', 'Зверева', '+7 999 234-01-23', 'larisa.zvereva@yandex.ru', 'г. Чебоксары, пр. Ленина, 42', '2025-07-15 10:00:00'),
('Альберт', 'Сергеев', '+7 999 345-12-34', 'albert.sergeev@gmail.com', 'г. Улан-Удэ, ул. Смолина, 8', '2025-08-02 13:30:00'),
('Регина', 'Гаврилова', '+7 999 456-23-45', 'regina.gavrilova@bk.ru', 'г. Нальчик, пр. Ленина, 29', '2025-08-18 16:45:00'),
('Вячеслав', 'Акимов', '+7 999 567-34-56', 'vyacheslav.akimov@mail.ru', 'г. Махачкала, ул. Имама Шамиля, 11', '2025-09-05 09:15:00'),
('Кристина', 'Фокина', '+7 999 678-45-67', 'kristina.fokina@yandex.ru', 'г. Грозный, пр. Путина, 45', '2025-09-20 14:00:00'),
('Константин', 'Мартынов', '+7 999 789-56-78', 'konstantin.martynov@gmail.com', 'г. Владикавказ, ул. Кирова, 18', '2025-10-02 11:30:00'),
('Марина', 'Романова', '+7 999 890-67-89', 'marina.romanova@bk.ru', 'г. Элиста, ул. Ленина, 5', '2025-10-15 15:00:00');

-- ============================================================
-- 6. УСЛУГИ (60 ШТУК)
-- ============================================================

INSERT INTO services (name, description, price, duration, category) VALUES
('Замена масла (двигатель)', 'Замена моторного масла и масляного фильтра', 2500, 45, 'Техобслуживание'),
('Замена масла (АКПП)', 'Замена масла в автоматической коробке передач', 4500, 90, 'Техобслуживание'),
('Замена масла (МКПП)', 'Замена масла в механической коробке передач', 3500, 60, 'Техобслуживание'),
('Замена воздушного фильтра', 'Замена воздушного фильтра двигателя', 800, 15, 'Техобслуживание'),
('Замена салонного фильтра', 'Замена салонного фильтра', 600, 10, 'Техобслуживание'),
('Замена топливного фильтра', 'Замена топливного фильтра', 1200, 30, 'Техобслуживание'),
('Комплексное ТО', 'Полное техническое обслуживание автомобиля', 12000, 240, 'Техобслуживание'),
('Замена тормозных колодок передних', 'Замена передних тормозных колодок', 3500, 60, 'Тормозная система'),
('Замена тормозных колодок задних', 'Замена задних тормозных колодок', 3200, 60, 'Тормозная система'),
('Замена тормозных дисков', 'Замена тормозных дисков', 6000, 90, 'Тормозная система'),
('Замена тормозной жидкости', 'Замена тормозной жидкости', 1800, 45, 'Тормозная система'),
('Замена ремня ГРМ', 'Замена ремня ГРМ с роликами', 8500, 180, 'Двигатель'),
('Замена ремня генератора', 'Замена ремня генератора', 2500, 45, 'Двигатель'),
('Замена свечей зажигания', 'Замена комплекта свечей зажигания', 1800, 30, 'Двигатель'),
('Чистка инжектора', 'Ультразвуковая чистка форсунок', 4000, 90, 'Двигатель'),
('Замена антифриза', 'Замена охлаждающей жидкости', 2500, 60, 'Двигатель'),
('Диагностика двигателя', 'Компьютерная диагностика двигателя', 2000, 45, 'Диагностика'),
('Диагностика подвески', 'Полная диагностика ходовой части', 1500, 45, 'Диагностика'),
('Диагностика электроники', 'Диагностика электронных систем автомобиля', 2500, 60, 'Диагностика'),
('Развал-схождение', 'Регулировка углов установки колес', 3500, 90, 'Подвеска'),
('Замена амортизаторов', 'Замена передних/задних амортизаторов', 7500, 150, 'Подвеска'),
('Замена шаровых опор', 'Замена шаровых опор', 4000, 90, 'Подвеска'),
('Замена рулевых наконечников', 'Замена рулевых наконечников', 3500, 90, 'Рулевое'),
('Замена аккумулятора', 'Замена автомобильного аккумулятора', 1500, 20, 'Электрика'),
('Замена генератора', 'Замена генератора', 5500, 120, 'Электрика'),
('Замена стартера', 'Замена стартера', 5000, 90, 'Электрика'),
('Ремонт кондиционера', 'Ремонт системы кондиционирования', 5000, 120, 'Климат'),
('Заправка кондиционера', 'Заправка кондиционера фреоном', 3000, 45, 'Климат'),
('Балансировка колес', 'Балансировка 4 колес', 2000, 45, 'Шиномонтаж'),
('Шиномонтаж (комплект)', 'Сезонная смена шин', 4000, 90, 'Шиномонтаж'),
('Замена масла в дифференциале', 'Замена масла в заднем/переднем дифференциале', 3000, 60, 'Трансмиссия'),
('Замена масла в раздатке', 'Замена масла в раздаточной коробке', 3500, 60, 'Трансмиссия'),
('Замена охлаждающей жидкости', 'Полная замена охлаждающей жидкости', 3500, 90, 'Двигатель'),
('Замена топливного насоса', 'Замена топливного насоса', 5000, 120, 'Двигатель'),
('Замена катализатора', 'Замена катализатора', 15000, 240, 'Двигатель'),
('Замена лямбда-зонда', 'Замена кислородного датчика', 4000, 60, 'Двигатель'),
('Замена форсунок', 'Замена топливных форсунок', 8000, 180, 'Двигатель'),
('Замена цепи ГРМ', 'Замена цепи ГРМ с натяжителем', 12000, 300, 'Двигатель'),
('Замена прокладки ГБЦ', 'Замена прокладки головки блока цилиндров', 15000, 480, 'Двигатель'),
('Регулировка клапанов', 'Регулировка тепловых зазоров клапанов', 5000, 120, 'Двигатель'),
('Замена сайлентблоков', 'Замена сайлентблоков рычагов', 4000, 90, 'Подвеска'),
('Замена стабилизатора', 'Замена стоек стабилизатора', 2000, 45, 'Подвеска'),
('Замена пружин подвески', 'Замена пружин подвески', 5000, 120, 'Подвеска'),
('Замена подшипников ступицы', 'Замена передних/задних подшипников ступицы', 4500, 90, 'Подвеска'),
('Замена рулевой рейки', 'Замена рулевой рейки', 10000, 240, 'Рулевое'),
('Замена рулевого вала', 'Замена карданного вала рулевого управления', 6000, 120, 'Рулевое'),
('Замена ГУР', 'Замена насоса гидроусилителя руля', 7000, 150, 'Рулевое'),
('Замена подушек двигателя', 'Замена опор двигателя', 4000, 90, 'Двигатель'),
('Замена подушек КПП', 'Замена опор коробки передач', 3500, 90, 'Трансмиссия'),
('Замена сцепления', 'Замена комплекта сцепления', 10000, 240, 'Трансмиссия'),
('Замена выжимного подшипника', 'Замена выжимного подшипника сцепления', 4500, 120, 'Трансмиссия'),
('Замена масла в редукторе', 'Замена масла в редукторе заднего моста', 3000, 60, 'Трансмиссия'),
('Замена электролита АКБ', 'Замена электролита в аккумуляторе', 1000, 30, 'Электрика'),
('Замена предохранителей', 'Замена блока предохранителей', 2000, 45, 'Электрика'),
('Замена ламп фар', 'Замена ламп головного света', 500, 15, 'Электрика'),
('Замена датчика ABS', 'Замена датчика антиблокировочной системы', 3000, 60, 'Электрика'),
('Замена датчика температуры', 'Замена датчика температуры ОЖ', 1500, 30, 'Электрика'),
('Замена вентилятора радиатора', 'Замена электровентилятора системы охлаждения', 4500, 90, 'Двигатель'),
('Замена радиатора', 'Замена радиатора охлаждения', 8000, 180, 'Двигатель'),
('Замена термостата', 'Замена термостата', 2500, 45, 'Двигатель');

-- ============================================================
-- 7. АВТОМОБИЛИ ДЛЯ КЛИЕНТОВ (по 1-2 на клиента)
-- ============================================================

INSERT INTO client_cars (client_id, brand, model, year, license_plate, vin, color)
SELECT
    c.id,
    ELT(1 + FLOOR(RAND() * 20), 'Toyota', 'Hyundai', 'Kia', 'Renault', 'Volkswagen', 'Skoda', 'Ford', 'Nissan', 'BMW', 'Mercedes', 'Audi', 'Mazda', 'Subaru', 'Lexus', 'Honda', 'Chevrolet', 'Geely', 'Chery', 'Lada', 'Mitsubishi') AS brand,
    ELT(1 + FLOOR(RAND() * 10), 'Camry', 'Solaris', 'Rio', 'Logan', 'Polo', 'Octavia', 'Focus', 'Almera', '3 Series', 'A4') AS model,
    2008 + FLOOR(RAND() * 17) AS year,
    CONCAT(
        ELT(1 + FLOOR(RAND() * 12), 'А','В','Е','К','М','Н','О','Р','С','Т','У','Х'),
        FLOOR(100 + RAND() * 900),
        ELT(1 + FLOOR(RAND() * 12), 'А','В','Е','К','М','Н','О','Р','С','Т','У','Х'),
        FLOOR(10 + RAND() * 90)
    ) AS license_plate,
    UPPER(CONCAT('VIN', FLOOR(RAND() * 10000000), FLOOR(RAND() * 10000000))) AS vin,
    ELT(1 + FLOOR(RAND() * 8), 'Белый','Черный','Серебристый','Синий','Красный','Серый','Зеленый','Коричневый') AS color
FROM clients c
CROSS JOIN (SELECT 1 AS num UNION SELECT 2) nums
WHERE nums.num <= 1 + FLOOR(RAND() * 2)
ORDER BY c.id, nums.num;

-- ============================================================
-- 8. ЗАКАЗЫ (150 ЗАКАЗОВ)
-- ============================================================

INSERT INTO orders (client_id, service_id, order_date, status, total_amount, notes)
SELECT
    c.id AS client_id,
    s.id AS service_id,
    DATE_SUB(NOW(), INTERVAL FLOOR(RAND() * 730) DAY) AS order_date,
    ELT(1 + FLOOR(RAND() * 4), 'Завершено', 'В работе', 'Новый', 'Отменено') AS status,
    s.price AS total_amount,
    ELT(1 + FLOOR(RAND() * 5), '', 'Предварительная запись', 'Срочный ремонт', 'Плановое ТО', 'Диагностика') AS notes
FROM clients c
CROSS JOIN services s
WHERE RAND() < 0.03
LIMIT 150;

-- ============================================================
-- 9. ФИНАНСОВЫЕ ОПЕРАЦИИ (ДОХОДЫ + РАСХОДЫ)
-- ============================================================

-- Доходы от завершённых заказов
INSERT INTO financial_transactions (transaction_date, transaction_type, category, amount, client_id, order_id, description)
SELECT
    DATE(o.order_date) AS transaction_date,
    'income' AS transaction_type,
    'Ремонт автомобилей' AS category,
    o.total_amount AS amount,
    o.client_id,
    o.id,
    CONCAT('Оплата заказа #', o.id) AS description
FROM orders o
WHERE o.status = 'Завершено';

-- Расходы (60 операций)
INSERT INTO financial_transactions (transaction_date, transaction_type, category, amount, description)
SELECT
    DATE_SUB(NOW(), INTERVAL FLOOR(RAND() * 730) DAY) AS transaction_date,
    'expense' AS transaction_type,
    ELT(1 + FLOOR(RAND() * 8), 'Запчасти','Расходные материалы','Аренда помещения','Зарплата сотрудников','Коммунальные услуги','Реклама','Инструмент','Утилизация') AS category,
    1000 + FLOOR(RAND() * 50000) AS amount,
    CONCAT(ELT(1 + FLOOR(RAND() * 5), 'Закупка материалов', 'Аренда за месяц', 'Зарплата персонала', 'Коммунальные платежи', 'Рекламная кампания')) AS description
FROM clients c
LIMIT 60;

-- ============================================================
-- 10. ИСТОРИЯ ОБСЛУЖИВАНИЯ (для каждого автомобиля)
-- ============================================================

INSERT INTO service_history (car_id, order_id, service_date, service_type, mileage, cost, master_name, notes)
SELECT
    car.id AS car_id,
    o.id AS order_id,
    COALESCE(o.order_date, DATE_SUB(NOW(), INTERVAL FLOOR(RAND() * 730) DAY)) AS service_date,
    s.name AS service_type,
    FLOOR(10000 + RAND() * 140000) AS mileage,
    s.price AS cost,
    ELT(1 + FLOOR(RAND() * 4), 'Сергей Иванов', 'Алексей Смирнов', 'Дмитрий Козлов', 'Иван Петров') AS master_name,
    ELT(1 + FLOOR(RAND() * 5), '', 'Замена по регламенту', 'По рекомендации', 'Срочная замена', 'Плановое ТО') AS notes
FROM client_cars car
CROSS JOIN services s
LEFT JOIN orders o ON o.client_id = car.client_id AND o.service_id = s.id
WHERE RAND() < 0.15
LIMIT 250;

-- ============================================================
-- 11. ЗАПИСИ КЛИЕНТОВ
-- ============================================================

INSERT INTO appointments (client_id, car_id, service_id, appointment_date, appointment_time, master_name, status, notes)
SELECT
    c.id AS client_id,
    car.id AS car_id,
    s.id AS service_id,
    DATE_ADD(CURDATE(), INTERVAL FLOOR(RAND() * 60) DAY) AS appointment_date,
    SEC_TO_TIME(9 + FLOOR(RAND() * 8) * 3600) AS appointment_time,
    ELT(1 + FLOOR(RAND() * 3), 'Сергей Иванов', 'Алексей Смирнов', 'Дмитрий Козлов') AS master_name,
    ELT(1 + FLOOR(RAND() * 4), 'pending', 'confirmed', 'completed', 'cancelled') AS status,
    ELT(1 + FLOOR(RAND() * 4), '', 'Просьба позвонить перед выездом', 'Нужна диагностика', 'Срочно') AS notes
FROM clients c
CROSS JOIN client_cars car ON car.client_id = c.id
CROSS JOIN services s
WHERE RAND() < 0.02
LIMIT 100;

-- ============================================================
-- 12. СМЕНЫ ДЛЯ МАСТЕРОВ
-- ============================================================

INSERT INTO shifts (user_id, username, full_name, role, shift_start, shift_end, duration_minutes, status, start_note, end_note)
SELECT
    u.id,
    u.username,
    u.full_name,
    u.role,
    DATE_SUB(NOW(), INTERVAL (day_num * 24) HOUR) AS shift_start,
    DATE_SUB(NOW(), INTERVAL (day_num * 24 - 8) HOUR) AS shift_end,
    480 AS duration_minutes,
    'closed' AS status,
    'Начало рабочего дня' AS start_note,
    'Конец рабочего дня' AS end_note
FROM users u
CROSS JOIN (SELECT 1 AS day_num UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5
            UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9 UNION SELECT 10
            UNION SELECT 11 UNION SELECT 12 UNION SELECT 13 UNION SELECT 14 UNION SELECT 15) days
WHERE u.role IN ('master', 'manager')
LIMIT 60;

-- ============================================================
-- 13. ЛОГИ ДЕЙСТВИЙ
-- ============================================================

INSERT INTO audit_log (user_id, username, user_role, action_type, entity_type, entity_id, details, created_at)
SELECT
    u.id,
    u.username,
    u.role,
    ELT(1 + FLOOR(RAND() * 6), 'LOGIN_SUCCESS', 'CREATE', 'UPDATE', 'DELETE', 'STATUS_CHANGE', 'FINANCIAL') AS action_type,
    ELT(1 + FLOOR(RAND() * 5), 'order', 'client', 'service', 'appointment', 'financial') AS entity_type,
    FLOOR(1 + RAND() * 100) AS entity_id,
    CONCAT('Действие пользователя ', u.username, ' - ', ELT(1 + FLOOR(RAND() * 3), 'создание', 'изменение', 'удаление')) AS details,
    DATE_SUB(NOW(), INTERVAL FLOOR(RAND() * 180) DAY) AS created_at
FROM users u
CROSS JOIN (SELECT 1 AS n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6) nums
LIMIT 150;

-- ============================================================
-- 14. ВКЛЮЧАЕМ ПРОВЕРКУ КЛЮЧЕЙ
-- ============================================================

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- 15. ИТОГОВАЯ СТАТИСТИКА
-- ============================================================

SELECT '✅ БАЗА ДАННЫХ УСПЕШНО СОЗДАНА!' AS Status;
SELECT '📊 СТАТИСТИКА:' AS Info;
SELECT COUNT(*) AS clients_count FROM clients;
SELECT COUNT(*) AS services_count FROM services;
SELECT COUNT(*) AS cars_count FROM client_cars;
SELECT COUNT(*) AS orders_count FROM orders;
SELECT COUNT(*) AS financial_transactions_count FROM financial_transactions;
SELECT COUNT(*) AS service_history_count FROM service_history;
SELECT COUNT(*) AS appointments_count FROM appointments;
SELECT COUNT(*) AS shifts_count FROM shifts;
SELECT COUNT(*) AS audit_log_count FROM audit_log;

SELECT '🔐 ДАННЫЕ ДЛЯ ВХОДА:' AS LoginInfo;
SELECT 'admin / admin123 - Администратор (полный доступ)' AS Admin;
SELECT 'manager / manager123 - Менеджер (управление заказами)' AS Manager;
SELECT 'master / master123 - Мастер (работа с заказами)' AS Master;
SELECT 'cashier / cashier123 - Кассир (финансы)' AS Cashier;