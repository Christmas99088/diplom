"""
Универсальный установщик зависимостей для проекта Автосервис
Запустите этот файл перед первым запуском приложения
"""

import subprocess
import sys
import os
import platform

# Список всех необходимых библиотек
REQUIRED_PACKAGES = [
    # Основные библиотеки
    "mysql-connector-python==8.1.0",
    "requests==2.31.0",
    "matplotlib==3.7.2",
    "numpy==1.24.3",
    "openpyxl==3.1.2",
    "scikit-learn==1.3.0",

    # Библиотеки для сервера
    "fastapi==0.104.1",
    "uvicorn==0.24.0",
    "python-dotenv==1.0.0",
    "pydantic==2.5.0",
    "python-multipart==0.0.6",
    "python-jose[cryptography]==3.3.0",
    "passlib[bcrypt]==1.7.4",
    "cryptography==41.0.7",
    "redis==5.0.1",

    # Для создания ярлыков (Windows)
    "pywin32==306",
]


def print_header(text):
    """Печать заголовка"""
    print("\n" + "=" * 60)
    print(f"  {text}")
    print("=" * 60)


def check_python_version():
    """Проверка версии Python"""
    version = sys.version_info
    print(f"🐍 Python версия: {version.major}.{version.minor}.{version.micro}")

    if version.major < 3 or (version.major == 3 and version.minor < 8):
        print("⚠️  ВНИМАНИЕ: Рекомендуется Python 3.8 или выше")
        return False
    return True


def check_pip():
    """Проверка наличия pip"""
    try:
        subprocess.run([sys.executable, "-m", "pip", "--version"],
                       capture_output=True, check=True)
        print("✅ pip установлен")
        return True
    except:
        print("❌ pip не найден. Установите pip")
        return False


def install_package(package):
    """Установка одного пакета"""
    try:
        print(f"   📦 Установка: {package[:40]}...", end=" ")
        subprocess.run([sys.executable, "-m", "pip", "install", package,
                        "--quiet", "--no-cache-dir"],
                       check=True, capture_output=True)
        print("✅")
        return True
    except subprocess.CalledProcessError as e:
        print("❌")
        print(f"      Ошибка: {e}")
        return False


def install_all_packages():
    """Установка всех пакетов"""
    print_header("УСТАНОВКА ЗАВИСИМОСТЕЙ")

    # Обновляем pip
    print("\n🔄 Обновление pip...")
    subprocess.run([sys.executable, "-m", "pip", "install", "--upgrade", "pip", "--quiet"])

    success_count = 0
    fail_count = 0

    for package in REQUIRED_PACKAGES:
        if install_package(package):
            success_count += 1
        else:
            fail_count += 1

    print("\n" + "=" * 60)
    print(f"✅ Успешно установлено: {success_count}")
    if fail_count > 0:
        print(f"❌ Ошибок при установке: {fail_count}")
        print("\n💡 Попробуйте установить проблемные библиотеки вручную:")
        for pkg in REQUIRED_PACKAGES:
            if "scikit-learn" in pkg:
                print(f"   pip install scikit-learn")
            elif "mysql-connector" in pkg:
                print(f"   pip install mysql-connector-python")
            elif "python-jose" in pkg:
                print(f"   pip install python-jose[cryptography]")
    print("=" * 60)


def create_requirements_file():
    """Создание requirements.txt"""
    print_header("СОЗДАНИЕ ФАЙЛА requirements.txt")

    requirements = "\n".join(REQUIRED_PACKAGES)
    with open("requirements.txt", "w", encoding="utf-8") as f:
        f.write(requirements)
    print("✅ Файл requirements.txt создан")


def check_and_create_venv():
    """Проверка и создание виртуального окружения"""
    print_header("ПРОВЕРКА ВИРТУАЛЬНОГО ОКРУЖЕНИЯ")

    if hasattr(sys, 'real_prefix') or (hasattr(sys, 'base_prefix') and sys.base_prefix != sys.prefix):
        print("✅ Виртуальное окружение уже активно")
        return True

    try:
        import venv
        print("📁 Создание виртуального окружения...")
        venv.create("venv", with_pip=True)
        print("✅ Виртуальное окружение создано")
        print("⚠️  Активируйте его вручную:")
        print("   Windows: venv\\Scripts\\activate")
        print("   Linux/Mac: source venv/bin/activate")
        return True
    except Exception as e:
        print(f"⚠️  Не удалось создать виртуальное окружение: {e}")
        return False


def main():
    """Главная функция"""
    print_header("УСТАНОВЩИК ЗАВИСИМОСТЕЙ ДЛЯ АВТОСЕРВИСА")
    print(f"💻 Операционная система: {platform.system()} {platform.release()}")

    # Проверяем Python
    if not check_python_version():
        response = input("\nПродолжить установку? (y/n): ")
        if response.lower() != 'y':
            return

    # Проверяем pip
    if not check_pip():
        return

    # Создаем requirements.txt
    create_requirements_file()

    # Устанавливаем зависимости
    install_all_packages()

    # Проверка установки
    print_header("ПРОВЕРКА УСТАНОВКИ")

    packages_to_check = ["mysql.connector", "requests", "matplotlib", "numpy", "openpyxl"]
    all_ok = True

    for pkg in packages_to_check:
        try:
            __import__(pkg)
            print(f"✅ {pkg} - установлен")
        except ImportError:
            print(f"❌ {pkg} - НЕ УСТАНОВЛЕН")
            all_ok = False

    print("\n" + "=" * 60)
    if all_ok:
        print("🎉 ВСЕ ЗАВИСИМОСТИ УСТАНОВЛЕНЫ УСПЕШНО!")
        print("\n🚀 Для запуска приложения:")
        print("   1. Запустите сервер: python server/main.py")
        print("   2. Запустите клиент: python main.py")
    else:
        print("⚠️  Некоторые библиотеки не установлены.")
        print("   Попробуйте установить их вручную:")
        print("   pip install mysql-connector-python requests matplotlib numpy openpyxl")
    print("=" * 60)


if __name__ == "__main__":
    main()