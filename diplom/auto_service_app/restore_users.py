import mysql.connector
import hashlib


def hash_password(password):
    return hashlib.sha256(password.encode()).hexdigest()


def restore_users():
    try:
        connection = mysql.connector.connect(
            host='localhost',
            user='root',
            password='root',
            database='auto_service_db'
        )

        cursor = connection.cursor()

        # Очищаем таблицу
        cursor.execute("DELETE FROM users")

        # Добавляем пользователей
        users = [
            ('admin', hash_password('admin123'), 'admin', 'Администратор Системы', 'admin@auto.ru', '+7 999 111-22-33'),
            ('manager', hash_password('manager123'), 'manager', 'Менеджер Сервиса', 'manager@auto.ru',
             '+7 999 222-33-44'),
            ('master', hash_password('master123'), 'master', 'Главный Мастер', 'master@auto.ru', '+7 999 333-44-55'),
            ('cashier', hash_password('cashier123'), 'cashier', 'Кассир', 'cashier@auto.ru', '+7 999 444-55-66'),
        ]

        for user in users:
            cursor.execute("""
                INSERT INTO users (username, password_hash, role, full_name, email, phone, is_active)
                VALUES (%s, %s, %s, %s, %s, %s, TRUE)
            """, user)

        connection.commit()

        print("✅ Пользователи восстановлены!")
        print("\n👥 СПИСОК ПОЛЬЗОВАТЕЛЕЙ:")
        cursor.execute("SELECT id, username, role, full_name FROM users")
        for row in cursor.fetchall():
            print(f"   ID: {row[0]}, Логин: {row[1]}, Роль: {row[2]}, ФИО: {row[3]}")

        cursor.close()
        connection.close()

    except Exception as e:
        print(f"❌ Ошибка: {e}")


if __name__ == "__main__":
    restore_users()