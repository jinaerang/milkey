"""슥슥 앱 만료일 확인 (무료 Apple ID 서명은 설치/갱신 후 7일).

Sideloadly 설치 기록(installations.db)에서 com.mykey.milkey 의 마지막 설치 시각을 읽어
만료까지 남은 일수를 출력한다. 읽기 전용.
출력 예: "last=2026-12-15 12:30 expires=2026-12-22 12:30 days_left=6.9 due=no"
"""
import datetime
import os
import sqlite3

DB = os.path.join(os.environ["LOCALAPPDATA"], "Sideloadly", "installations.db")
VALID_DAYS = 7
WARN_DAYS = 2

con = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
row = con.execute(
    "select max(last_updated) from installations "
    "where final_bundle_id like 'com.mykey.milkey%' and deleted_at is null"
).fetchone()
if not row or not row[0]:
    print("last=none due=unknown")
    raise SystemExit(0)

last = datetime.datetime.fromisoformat(row[0][:19].replace(" ", "T"))
expires = last + datetime.timedelta(days=VALID_DAYS)
left = (expires - datetime.datetime.now()).total_seconds() / 86400
print(f"last={last:%Y-%m-%d %H:%M} expires={expires:%Y-%m-%d %H:%M} "
      f"days_left={left:.1f} due={'yes' if left <= WARN_DAYS else 'no'}")
