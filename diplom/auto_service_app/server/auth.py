import hashlib
from jose import JWTError, jwt
from passlib.context import CryptContext
from datetime import datetime, timedelta
from config import Config
from database import db_manager

# Настройка хеширования паролей
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


def verify_password(plain_password, hashed_password):
    """Проверка пароля (поддерживает SHA-256 из БД)"""
    # Проверяем SHA-256 (как в вашей БД)
    sha256_hash = hashlib.sha256(plain_password.encode()).hexdigest()
    return sha256_hash == hashed_password


def authenticate_user(username: str, password: str):
    print(f"🔐 Попытка входа: username={username}, password={password[:3]}***")

    query = "SELECT * FROM users WHERE username = %s AND is_active = TRUE"
    users = db_manager.execute_query(query, (username,))

    if not users:
        print(f"❌ Пользователь {username} не найден")
        return None

    user = users[0]
    password_hash = user.get('password_hash')

    # Проверяем пароль
    if verify_password(password, password_hash):
        print(f"✅ Пароль верный для {username}")
        return user

    print(f"❌ Неверный пароль для {username}")
    return None


def create_access_token(data: dict, expires_delta: timedelta = None):
    """Создание JWT токена"""
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.utcnow() + expires_delta
    else:
        expire = datetime.utcnow() + timedelta(minutes=15)
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, Config.SECRET_KEY, algorithm=Config.ALGORITHM)
    return encoded_jwt