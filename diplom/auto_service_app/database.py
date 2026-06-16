import mysql.connector
from mysql.connector import Error
import requests
from datetime import datetime
from typing import List, Dict, Any, Optional

# ---------------------------- ОСНОВНОЙ КЛАСС DATABASE ----------------------------

class Database:
    """Класс для работы с БД: прямой MySQL + HTTP API (если нужно)"""

    def __init__(self, config):
        self.config = config

        # Параметры MySQL (берём из config или значения по умолчанию)
        self.host = getattr(config, 'MYSQL_HOST', 'localhost')
        self.user = getattr(config, 'MYSQL_USER', 'root')
        self.password = getattr(config, 'MYSQL_PASSWORD', 'root')
        self.database = getattr(config, 'MYSQL_DATABASE', 'auto_service_db')
        self.port = getattr(config, 'MYSQL_PORT', 3306)

        # Параметры API
        self.server_url = getattr(config, 'SERVER_URL', 'http://localhost:8000')
        self.token = None
        self.current_user = None
        self.server = True   # флаг, что используем API, но у нас есть ещё и прямой MySQL

        # Прямое MySQL-соединение
        self.connection = None
        self._connect_mysql()

        # Создаём таблицы, если их нет (для бесперебойной работы)
        self._init_required_tables()

    def _connect_mysql(self):
        """Устанавливает прямое соединение с MySQL"""
        try:
            self.connection = mysql.connector.connect(
                host=self.host,
                user=self.user,
                password=self.password,
                database=self.database,
                port=self.port
            )
            print("✅ Прямое MySQL-подключение установлено")
        except Error as e:
            print(f"❌ Ошибка подключения к MySQL: {e}")
            self.connection = None

    def _init_required_tables(self):
        """Создаёт отсутствующие таблицы, чтобы приложение не падало"""
        if not self.connection:
            return
        cursor = self.connection.cursor()
        # Таблица appointments
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS appointments (
                id INT AUTO_INCREMENT PRIMARY KEY,
                client_id INT NOT NULL,
                car_id INT NULL,
                service_id INT NOT NULL,
                appointment_date DATE NOT NULL,
                appointment_time TIME NOT NULL,
                master_name VARCHAR(100),
                status VARCHAR(20) DEFAULT 'pending',
                notes TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (client_id) REFERENCES clients(id) ON DELETE CASCADE,
                FOREIGN KEY (car_id) REFERENCES client_cars(id) ON DELETE SET NULL,
                FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE
            )
        """)
        # Таблица client_cars (если вдруг отсутствует)
        cursor.execute("""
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
            )
        """)
        # Таблица service_history
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS service_history (
                id INT AUTO_INCREMENT PRIMARY KEY,
                car_id INT NOT NULL,
                service_date DATE NOT NULL,
                service_type VARCHAR(100),
                mileage INT,
                next_mileage INT,
                cost DECIMAL(10,2),
                master_name VARCHAR(100),
                notes TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                FOREIGN KEY (car_id) REFERENCES client_cars(id) ON DELETE CASCADE
            )
        """)
        self.connection.commit()
        cursor.close()
        print("✅ Все необходимые таблицы проверены/созданы")

    # ---------------------------- МЕТОДЫ API (логин, клиенты, услуги, заказы) ----------------------------
    def _make_request(self, method, endpoint, data=None, need_auth=False):
        """Универсальный метод для запросов к API (сохранён как есть)"""
        url = f"{self.server_url}{endpoint}"
        headers = {"Content-Type": "application/json"}
        if need_auth and self.token:
            headers["Authorization"] = f"Bearer {self.token}"
        try:
            if method == 'GET':
                response = requests.get(url, headers=headers, timeout=10)
            elif method == 'POST':
                response = requests.post(url, json=data, headers=headers, timeout=10)
            elif method == 'PUT':
                response = requests.put(url, json=data, headers=headers, timeout=10)
            elif method == 'DELETE':
                response = requests.delete(url, headers=headers, timeout=10)
            else:
                return None
            if response.status_code == 200:
                return response.json()
            else:
                print(f"❌ Ошибка API: {response.status_code}")
                return None
        except Exception as e:
            print(f"❌ Ошибка запроса: {e}")
            return None

    def login(self, username, password):
        """Авторизация через API"""
        result = self._make_request('POST', '/api/auth/login', {
            'username': username,
            'password': password  # ← Пароль передаётся на сервер
        })

        if result and 'access_token' in result:
            self.token = result['access_token']
            self.current_user = result['user']
            return result['user']
        return None

    def get_clients(self):
        result = self._make_request('GET', '/api/clients', need_auth=True)
        if result:
            return [tuple(client.values()) for client in result]
        return []

    def get_clients_server(self):
        return self.get_clients()

    def add_client(self, first_name, last_name, phone="", email="", address=""):
        result = self._make_request('POST', '/api/clients', {
            'first_name': first_name, 'last_name': last_name, 'phone': phone,
            'email': email, 'address': address
        }, need_auth=True)
        return result.get('id') if result else None

    def delete_client(self, client_id):
        result = self._make_request('DELETE', f'/api/clients/{client_id}', need_auth=True)
        if result:
            return True, result.get('message', 'Клиент удален')
        return False, "Ошибка удаления"

    def get_services(self):
        result = self._make_request('GET', '/api/services', need_auth=True)
        if result:
            return [tuple(service.values()) for service in result]
        return []

    def get_services_server(self):
        return self.get_services()

    def add_service(self, name, description, price, duration, category=""):
        result = self._make_request('POST', '/api/services', {
            'name': name, 'description': description, 'price': float(price),
            'duration': int(duration), 'category': category
        }, need_auth=True)
        return result.get('id') if result else None

    def delete_service(self, service_id):
        result = self._make_request('DELETE', f'/api/services/{service_id}', need_auth=True)
        if result:
            return True, result.get('message', 'Услуга удалена')
        return False, "Ошибка удаления"

    def get_orders(self):
        result = self._make_request('GET', '/api/orders', need_auth=True)
        if result:
            orders = []
            for order in result:
                orders.append((
                    order.get('id'), order.get('first_name', ''), order.get('last_name', ''),
                    order.get('service_name', ''), order.get('status', 'В работе'),
                    order.get('total_amount', 0), order.get('order_date'), order.get('notes', '')
                ))
            return orders
        return []

    def get_orders_server(self):
        return self.get_orders()

    def add_order(self, client_id, service_id, total_amount, notes="", status="В работе"):
        result = self._make_request('POST', '/api/orders', {
            'client_id': client_id, 'service_id': service_id,
            'total_amount': float(total_amount), 'status': status, 'notes': notes
        }, need_auth=True)
        return result.get('id') if result else None

    def add_order_with_status(self, client_id, service_id, total_amount, status="В работе", notes=""):
        return self.add_order(client_id, service_id, total_amount, notes, status)

    def update_order_status(self, order_id, new_status, amount=None, category=None):
        """Обновление статуса заказа с автоматическим созданием финансовой операции"""
        try:
            cursor = self.connection.cursor(dictionary=True)

            # Получаем текущий статус и данные заказа
            cursor.execute("""
                SELECT o.status, o.total_amount, o.client_id, s.name as service_name
                FROM orders o
                LEFT JOIN services s ON o.service_id = s.id
                WHERE o.id = %s
            """, (order_id,))
            result = cursor.fetchone()

            if not result:
                cursor.close()
                return False

            current_status = result['status']
            total_amount = amount or result['total_amount']
            client_id = result['client_id']
            service_name = result['service_name']

            # Очищаем сумму от " руб." если это строка
            if isinstance(total_amount, str):
                total_amount = float(total_amount.replace(' руб.', '').replace(',', '').strip())

            # Обновляем статус заказа
            cursor.execute("UPDATE orders SET status = %s WHERE id = %s", (new_status, order_id))

            # Если заказ завершен и раньше не был завершен
            if new_status == "Завершено" and current_status != "Завершено":
                # Создаём финансовую операцию дохода
                cat = category or service_name or "Ремонт автомобилей"

                cursor.execute("""
                    INSERT INTO financial_transactions 
                    (transaction_date, transaction_type, category, amount, order_id, client_id, description)
                    VALUES (CURDATE(), 'income', %s, %s, %s, %s, %s)
                """, (cat, float(total_amount), order_id, client_id, f"Оплата заказа #{order_id}"))

                print(f"✅ Создана финансовая операция: {cat} на сумму {total_amount} руб.")

                # Добавляем запись в историю автомобиля (если есть)
                try:
                    cursor.execute("""
                        SELECT id FROM client_cars 
                        WHERE client_id = %s 
                        ORDER BY id DESC LIMIT 1
                    """, (client_id,))
                    car = cursor.fetchone()

                    if car:
                        cursor.execute("""
                            INSERT INTO service_history 
                            (car_id, order_id, service_date, service_type, cost, master_name, notes)
                            VALUES (%s, %s, CURDATE(), %s, %s, %s, %s)
                        """, (car['id'], order_id, cat, float(total_amount),
                              self.user_manager.current_user[
                                  'full_name'] if self.user_manager.current_user else 'Система',
                              f"Автоматически из заказа #{order_id}"))
                        print(f"✅ Запись добавлена в историю автомобиля")
                except Exception as e:
                    print(f"⚠️ Не удалось добавить запись в историю: {e}")

            self.connection.commit()
            cursor.close()
            print(f"✅ Статус заказа #{order_id} изменен на '{new_status}'")
            return True

        except Exception as e:
            print(f"❌ Ошибка обновления статуса заказа: {e}")
            return False

    def delete_order(self, order_id):
        result = self._make_request('DELETE', f'/api/orders/{order_id}', need_auth=True)
        if result:
            return True, result.get('message', 'Заказ удален')
        return False, "Ошибка удаления"

    def get_financial_report(self, period_type="month", year=None, month=None):
        """Получение финансового отчета за период"""
        try:
            cursor = self.connection.cursor(dictionary=True)

            if year is None:
                year = datetime.now().year
            if month is None:
                month = datetime.now().month

            conditions = []
            params = []

            if period_type == "month":
                conditions.append("YEAR(transaction_date) = %s")
                conditions.append("MONTH(transaction_date) = %s")
                params.extend([year, month])
            elif period_type == "year":
                conditions.append("YEAR(transaction_date) = %s")
                params.append(year)
            else:
                conditions.append("YEAR(transaction_date) = %s")
                params.append(year)

            where_clause = " AND ".join(conditions) if conditions else "1=1"

            query = f"""
                SELECT 
                    transaction_type,
                    COALESCE(category, 'Без категории') as category,
                    COUNT(*) as count,
                    SUM(amount) as total_amount
                FROM financial_transactions
                WHERE {where_clause}
                GROUP BY transaction_type, category
                ORDER BY transaction_type, total_amount DESC
            """

            cursor.execute(query, tuple(params))
            results = cursor.fetchall()

            total_income = 0
            total_expense = 0

            report_data = []
            for row in results:
                trans_type = row['transaction_type']
                total = float(row['total_amount']) if row['total_amount'] else 0

                if trans_type == 'income':
                    total_income += total
                else:
                    total_expense += total

                report_data.append((
                    trans_type,
                    row['category'],
                    row['count'],
                    total
                ))

            cursor.close()

            print(f"📊 Финансовый отчет: доход={total_income}, расход={total_expense}")

            return {
                'total_income': total_income,
                'total_expense': total_expense,
                'profit': total_income - total_expense,
                'total_transactions': len(report_data),
                'report_data': report_data
            }

        except Exception as e:
            print(f"❌ Ошибка получения финансового отчета: {e}")
            return {
                'total_income': 0,
                'total_expense': 0,
                'profit': 0,
                'total_transactions': 0,
                'report_data': []
            }

    def get_financial_report_server(self, period_type="month", year=None, month=None):
        """Получение финансового отчета через API"""
        try:
            params = f"?period_type={period_type}"
            if year:
                params += f"&year={year}"
            if month:
                params += f"&month={month}"

            result = self._make_request('GET', f'/api/financial/report{params}', need_auth=True)

            if result:
                report_data = []
                for row in result.get('report_data', []):
                    report_data.append((
                        row.get('transaction_type'),
                        row.get('category'),
                        row.get('count'),
                        row.get('total_amount')
                    ))

                return {
                    'total_income': result.get('total_income', 0),
                    'total_expense': result.get('total_expense', 0),
                    'profit': result.get('profit', 0),
                    'total_transactions': result.get('total_transactions', 0),
                    'report_data': report_data
                }

            return {
                'total_income': 0,
                'total_expense': 0,
                'profit': 0,
                'total_transactions': 0,
                'report_data': []
            }

        except Exception as e:
            print(f"❌ Ошибка получения финансового отчета: {e}")
            return {
                'total_income': 0,
                'total_expense': 0,
                'profit': 0,
                'total_transactions': 0,
                'report_data': []
            }

    def add_financial_transaction(self, *args, **kwargs):
        pass

    def get_statistics(self):
        return {}

    def get_client_count(self):
        return len(self.get_clients())

    def get_service_count(self):
        return len(self.get_services())

    def get_order_count(self):
        return len(self.get_orders())

    def get_total_income(self):
        return 0

    def close(self):
        if self.connection and self.connection.is_connected():
            self.connection.close()
            print("🔌 MySQL-соединение закрыто")


# ---------------------------- КЛАСС APPOINTMENT_MANAGER ----------------------------
class AppointmentManager:
    """Менеджер для работы с записями (appointments) через прямое MySQL-соединение"""

    def __init__(self, db):
        self.db = db   # db.connection должен быть активен

    def get_available_slots(self, date, master_name=None):
        """Возвращает список свободных временных слотов (упрощённо – все стандартные)"""
        slots = [
            {"time": "09:00", "time_end": "10:00", "master": master_name or "Любой мастер"},
            {"time": "10:00", "time_end": "11:00", "master": master_name or "Любой мастер"},
            {"time": "11:00", "time_end": "12:00", "master": master_name or "Любой мастер"},
            {"time": "12:00", "time_end": "13:00", "master": master_name or "Любой мастер"},
            {"time": "13:00", "time_end": "14:00", "master": master_name or "Любой мастер"},
            {"time": "14:00", "time_end": "15:00", "master": master_name or "Любой мастер"},
            {"time": "15:00", "time_end": "16:00", "master": master_name or "Любой мастер"},
            {"time": "16:00", "time_end": "17:00", "master": master_name or "Любой мастер"},
            {"time": "17:00", "time_end": "18:00", "master": master_name or "Любой мастер"},
        ]
        # При желании здесь можно проверять уже занятые слоты из БД
        return slots

    def create_appointment(self, client_id, car_id, service_id, appointment_date, appointment_time, master_name, notes=""):
        """Создаёт новую запись в таблице appointments"""
        if not self.db.connection:
            raise Exception("Нет подключения к БД")
        cursor = self.db.connection.cursor()
        try:
            cursor.execute("""
                INSERT INTO appointments 
                (client_id, car_id, service_id, appointment_date, appointment_time, master_name, notes, status)
                VALUES (%s, %s, %s, %s, %s, %s, %s, 'pending')
            """, (client_id, car_id, service_id, appointment_date, appointment_time, master_name, notes))
            self.db.connection.commit()
            return cursor.lastrowid
        except Exception as e:
            self.db.connection.rollback()
            raise e
        finally:
            cursor.close()

    def get_appointments(self, date=None, client_id=None, status=None):
        """Возвращает список записей с фильтрами"""
        if not self.db.connection:
            return []
        cursor = self.db.connection.cursor(dictionary=True)
        query = """
            SELECT a.*, 
                   c.first_name, c.last_name, c.phone,
                   ct.brand, ct.model, ct.license_plate,
                   s.name as service_name
            FROM appointments a
            LEFT JOIN clients c ON a.client_id = c.id
            LEFT JOIN client_cars ct ON a.car_id = ct.id
            LEFT JOIN services s ON a.service_id = s.id
            WHERE 1=1
        """
        params = []
        if date:
            query += " AND a.appointment_date = %s"
            params.append(date)
        if client_id:
            query += " AND a.client_id = %s"
            params.append(client_id)
        if status:
            query += " AND a.status = %s"
            params.append(status)
        query += " ORDER BY a.appointment_date, a.appointment_time"
        cursor.execute(query, params)
        result = cursor.fetchall()
        cursor.close()
        return result

    def update_appointment_status(self, appointment_id, new_status):
        """Обновляет статус записи"""
        if not self.db.connection:
            return False
        cursor = self.db.connection.cursor()
        try:
            cursor.execute("UPDATE appointments SET status = %s WHERE id = %s", (new_status, appointment_id))
            self.db.connection.commit()
            return True
        except Exception:
            return False
        finally:
            cursor.close()


# ---------------------------- КЛАССЫ ДЛЯ СОВМЕСТИМОСТИ ----------------------------
class UserManager:
    def __init__(self, db):
        self.db = db
        self.current_user = None

    def authenticate(self, username, password):
        """Аутентификация через сервер"""
        user = self.db.login(username, password)  # ← Передаёт пароль на сервер
        if user:
            self.current_user = user
            return user
        return None

    def logout(self):
        self.current_user = None

    def check_permission(self, permission):
        if not self.current_user:
            return False
        role = self.current_user.get('role')
        if role == 'admin':
            return True
        role_permissions = {
            'manager': ['view_clients', 'edit_clients', 'view_services', 'edit_services',
                        'view_orders', 'edit_orders', 'view_finance', 'view_reports', 'export_reports'],
            'master': ['view_clients', 'view_services', 'view_orders', 'edit_orders'],
            'cashier': ['view_clients', 'view_orders', 'view_finance', 'edit_finance']
        }
        return permission in role_permissions.get(role, [])

    def get_all_users(self):
        """Получение всех пользователей из базы данных"""
        try:
            cursor = self.db.connection.cursor(dictionary=True)
            cursor.execute("""
                SELECT id, username, role, full_name, email, phone, is_active, last_login, created_at
                FROM users
                ORDER BY id
            """)
            users = cursor.fetchall()
            cursor.close()
            return users
        except Exception as e:
            print(f"❌ Ошибка получения пользователей: {e}")
            return []

    def add_user(self, username, password, role, full_name, email="", phone=""):
        """Добавление нового пользователя в базу данных"""
        import hashlib

        try:
            password_hash = hashlib.sha256(password.encode()).hexdigest()
            cursor = self.db.connection.cursor()
            cursor.execute("""
                INSERT INTO users (username, password_hash, role, full_name, email, phone, is_active)
                VALUES (%s, %s, %s, %s, %s, %s, TRUE)
            """, (username, password_hash, role, full_name, email, phone))
            self.db.connection.commit()
            user_id = cursor.lastrowid
            cursor.close()
            return user_id
        except Exception as e:
            print(f"❌ Ошибка добавления пользователя: {e}")
            return None

    def update_user(self, user_id, **kwargs):
        """Обновление данных пользователя"""
        try:
            cursor = self.db.connection.cursor()
            allowed_fields = ['full_name', 'role', 'email', 'phone', 'is_active']
            updates = []
            values = []

            for field in allowed_fields:
                if field in kwargs:
                    updates.append(f"{field} = %s")
                    values.append(kwargs[field])

            if updates:
                values.append(user_id)
                query = f"UPDATE users SET {', '.join(updates)} WHERE id = %s"
                cursor.execute(query, values)
                self.db.connection.commit()

            cursor.close()
            return True
        except Exception as e:
            print(f"❌ Ошибка обновления пользователя: {e}")
            return False

    def change_password(self, user_id, new_password):
        """Смена пароля пользователя"""
        import hashlib

        try:
            password_hash = hashlib.sha256(new_password.encode()).hexdigest()
            cursor = self.db.connection.cursor()
            cursor.execute("UPDATE users SET password_hash = %s WHERE id = %s", (password_hash, user_id))
            self.db.connection.commit()
            cursor.close()
            return True
        except Exception as e:
            print(f"❌ Ошибка смены пароля: {e}")
            return False

    def delete_user(self, user_id):
        """Удаление пользователя из базы данных"""
        try:
            cursor = self.db.connection.cursor()
            cursor.execute("DELETE FROM users WHERE id = %s", (user_id,))
            self.db.connection.commit()
            cursor.close()
            return True
        except Exception as e:
            print(f"❌ Ошибка удаления пользователя: {e}")
            return False


class AuditLogger:
    """Класс для логирования действий пользователей в БД"""

    def __init__(self, db, user_manager):
        self.db = db
        self.user_manager = user_manager

    def log(self, action_type, entity_type=None, entity_id=None, details=None, **kwargs):
        """Запись действия в лог (в БД и консоль)"""
        user = self.user_manager.current_user
        user_id = user['id'] if user else None
        username = user['username'] if user else 'system'
        user_role = user['role'] if user else 'system'

        # Вывод в консоль для отладки
        print(f"📝 Лог: {action_type} - {details}")

        # Запись в базу данных
        if self.db and self.db.connection:
            try:
                cursor = self.db.connection.cursor()
                cursor.execute("""
                    INSERT INTO audit_log (user_id, username, user_role, action_type, 
                                           entity_type, entity_id, details, created_at)
                    VALUES (%s, %s, %s, %s, %s, %s, %s, NOW())
                """, (user_id, username, user_role, action_type, entity_type, entity_id, details))
                self.db.connection.commit()
                cursor.close()
            except Exception as e:
                print(f"⚠️ Ошибка записи лога в БД: {e}")

    def get_logs(self, limit=100, user_id=None, action_type=None, date_from=None, date_to=None):
        """Получение логов из базы данных с фильтрацией"""
        try:
            cursor = self.db.connection.cursor(dictionary=True)

            query = "SELECT * FROM audit_log WHERE 1=1"
            params = []

            if user_id:
                query += " AND user_id = %s"
                params.append(user_id)

            if action_type:
                query += " AND action_type = %s"
                params.append(action_type)

            if date_from:
                query += " AND created_at >= %s"
                params.append(date_from)

            if date_to:
                query += " AND created_at <= %s"
                params.append(date_to)

            query += " ORDER BY created_at DESC LIMIT %s"
            params.append(limit)

            cursor.execute(query, params)
            logs = cursor.fetchall()
            cursor.close()
            return logs

        except Exception as e:
            print(f"❌ Ошибка получения логов: {e}")
            return []


class ShiftManager:
    """Менеджер для управления рабочими сменами"""

    def __init__(self, db, user_manager):
        self.db = db
        self.user_manager = user_manager

    def is_shift_active(self, user_id=None):
        """Проверка, активна ли смена у пользователя"""
        if user_id is None and self.user_manager.current_user:
            user_id = self.user_manager.current_user['id']

        if not user_id:
            return False

        try:
            cursor = self.db.connection.cursor(dictionary=True)
            cursor.execute("""
                SELECT s.*, a.id as active_id 
                FROM shifts s
                JOIN active_shift a ON s.id = a.shift_id
                WHERE a.user_id = %s AND s.status = 'active'
            """, (user_id,))
            result = cursor.fetchone()
            cursor.close()
            return result is not None
        except Exception as e:
            print(f"Ошибка проверки смены: {e}")
            return False

    def start_shift(self, user_id=None, note=""):
        """Начало смены"""
        if user_id is None and self.user_manager.current_user:
            user = self.user_manager.current_user
            user_id = user['id']
            username = user['username']
            full_name = user['full_name']
            role = user['role']
        else:
            return False, "Пользователь не найден"

        if self.is_shift_active(user_id):
            return False, "Смена уже активна"

        try:
            cursor = self.db.connection.cursor()

            cursor.execute("""
                INSERT INTO shifts (user_id, username, full_name, role, shift_start, status, note)
                VALUES (%s, %s, %s, %s, NOW(), 'active', %s)
            """, (user_id, username, full_name, role, note))

            shift_id = cursor.lastrowid

            # Убрали start_time, так как оно добавляется автоматически DEFAULT CURRENT_TIMESTAMP
            cursor.execute("""
                INSERT INTO active_shift (user_id, shift_id, note)
                VALUES (%s, %s, %s)
            """, (user_id, shift_id, note))

            self.db.connection.commit()
            cursor.close()

            # Логируем начало смены
            if hasattr(self.db, 'audit_logger') and self.db.audit_logger:
                self.db.audit_logger.log(
                    action_type='SHIFT_START',
                    entity_type='shift',
                    entity_id=shift_id,
                    details=f"Начало смены: {full_name}. {note}"
                )

            return True, f"Смена начата в {datetime.now().strftime('%H:%M:%S')}"

        except Exception as e:
            print(f"Ошибка начала смены: {e}")
            return False, f"Ошибка: {e}"
    def end_shift(self, user_id=None, note=""):
        """Завершение смены"""
        if user_id is None and self.user_manager.current_user:
            user = self.user_manager.current_user
            user_id = user['id']
            full_name = user['full_name']

        if not user_id:
            return False, "Пользователь не найден"

        if not self.is_shift_active(user_id):
            return False, "Нет активной смены"

        try:
            cursor = self.db.connection.cursor(dictionary=True)

            cursor.execute("""
                SELECT s.*, a.id as active_id
                FROM shifts s
                JOIN active_shift a ON s.id = a.shift_id
                WHERE a.user_id = %s AND s.status = 'active'
            """, (user_id,))
            shift = cursor.fetchone()

            if not shift:
                return False, "Смена не найдена"

            from datetime import datetime
            start_time = shift['shift_start']
            end_time = datetime.now()
            duration = int((end_time - start_time).total_seconds() / 60)

            cursor.execute("""
                UPDATE shifts 
                SET shift_end = NOW(), duration_minutes = %s, status = 'closed', 
                    note = CONCAT(IFNULL(note, ''), ' ', %s)
                WHERE id = %s
            """, (duration, note, shift['id']))

            cursor.execute("DELETE FROM active_shift WHERE user_id = %s", (user_id,))

            self.db.connection.commit()
            cursor.close()

            # Логируем завершение смены
            if hasattr(self.db, 'audit_logger') and self.db.audit_logger:
                hours = duration // 60
                minutes = duration % 60
                self.db.audit_logger.log(
                    action_type='SHIFT_END',
                    entity_type='shift',
                    entity_id=shift['id'],
                    details=f"Окончание смены: {full_name}. Длительность: {hours}ч {minutes}мин. {note}"
                )

            return True, f"Смена завершена. Длительность: {duration} минут"

        except Exception as e:
            print(f"Ошибка завершения смены: {e}")
            return False, f"Ошибка: {e}"

    def get_current_shift_info(self, user_id=None):
        """Получение информации о текущей смене"""
        if user_id is None and self.user_manager.current_user:
            user_id = self.user_manager.current_user['id']

        if not user_id:
            return None

        # Проверяем, есть ли соединение с БД
        if not self.db.connection:
            print("⚠️ Нет соединения с базой данных")
            return None

        try:
            cursor = self.db.connection.cursor(dictionary=True)
            cursor.execute("""
                SELECT s.*, 
                       TIMESTAMPDIFF(MINUTE, s.shift_start, NOW()) as current_duration
                FROM shifts s
                JOIN active_shift a ON s.id = a.shift_id
                WHERE a.user_id = %s AND s.status = 'active'
            """, (user_id,))
            result = cursor.fetchone()
            cursor.close()
            return result
        except Exception as e:
            print(f"Ошибка получения информации о смене: {e}")
            return None

    def get_shifts_history(self, user_id=None, days=30):
        """Получение истории смен за период"""
        try:
            cursor = self.db.connection.cursor(dictionary=True)

            if user_id:
                cursor.execute("""
                    SELECT * FROM shifts 
                    WHERE user_id = %s 
                    AND shift_start >= DATE_SUB(NOW(), INTERVAL %s DAY)
                    ORDER BY shift_start DESC
                """, (user_id, days))
            else:
                cursor.execute("""
                    SELECT * FROM shifts 
                    WHERE shift_start >= DATE_SUB(NOW(), INTERVAL %s DAY)
                    ORDER BY shift_start DESC
                """, (days,))

            result = cursor.fetchall()
            cursor.close()
            return result
        except Exception as e:
            print(f"Ошибка получения истории смен: {e}")
            return []