"""Veritabanı bağlantısı: bağlantı havuzu ve transaction yardımcıları (M4).

Bağlantı bilgileri ortam değişkenlerinden okunur; parola depoya yazılmaz:
    VT_HOST (localhost), VT_PORT (3306), VT_KULLANICI (root), VT_ADI (yemek_siparis), VT_PAROLA
VT_PAROLA tanımlı değilse program açılırken parola sorulur.
"""

import getpass
import os
from contextlib import contextmanager

import mariadb

_havuz = None


def havuz():
    """Uygulama boyunca tek bir bağlantı havuzu kullanılır; her istek havuzdan bağlantı alıp geri bırakır."""
    global _havuz
    if _havuz is None:
        kullanici = os.environ.get("VT_KULLANICI", "root")
        parola = os.environ.get("VT_PAROLA")
        if parola is None:
            parola = getpass.getpass(f"MariaDB '{kullanici}' parolası: ")
        _havuz = mariadb.ConnectionPool(
            pool_name="yemek_siparis",
            pool_size=4,
            host=os.environ.get("VT_HOST", "localhost"),
            port=int(os.environ.get("VT_PORT", "3306")),
            user=kullanici,
            password=parola,
            database=os.environ.get("VT_ADI", "yemek_siparis"),
        )
    return _havuz


def _oturumu_hazirla(con):
    """Havuz, geri bırakılan bağlantıyı sıfırlar; sıfırlama autocommit ve time_zone ayarlarını sunucunun
    varsayılanına döndürür. Bu yüzden ayarlar bağlantı havuzdan her alındığında yeniden yapılır.
    Aksi hâlde ikinci kullanımda autocommit açık kalır ve hatalı bir işlemin ilk adımları kalıcı olur
    (denendi: hatalı sipariş geri alınmadı)."""
    cur = con.cursor()
    try:
        # Zamanlar TIMESTAMP; oturumun saat dilimi Türkiye saati olmalı (KG-18).
        cur.execute("SET SESSION autocommit = 0, time_zone = '+03:00'")
    finally:
        cur.close()


@contextmanager
def baglanti():
    """Havuzdan bir bağlantı alır; iş bitince açık kalan transaction'ı geri alıp bağlantıyı havuza bırakır."""
    con = havuz().get_connection()
    try:
        _oturumu_hazirla(con)
        yield con
    finally:
        try:
            con.rollback()
        finally:
            con.close()  # havuzdan alınan bağlantıda close(), bağlantıyı havuza geri verir


@contextmanager
def islem():
    """Tek transaction: blok hatasız biterse COMMIT, herhangi bir adımda hata olursa ROLLBACK.

    Kullanım:
        with islem() as cur:
            cur.execute(...)
            cur.execute(...)
    """
    with baglanti() as con:
        cur = con.cursor()
        try:
            cur.execute("START TRANSACTION")
            yield cur
            con.commit()
        except Exception:
            con.rollback()
            raise
        finally:
            cur.close()


def sorgu(sql, parametreler=()):
    """Salt okunur sorgu: satırları sözlük listesi olarak döndürür. Parametreler her zaman ? ile verilir."""
    with baglanti() as con:
        cur = con.cursor(dictionary=True)
        try:
            cur.execute(sql, parametreler)
            return cur.fetchall()
        finally:
            cur.close()
