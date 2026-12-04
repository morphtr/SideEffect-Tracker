import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parent / "sider.db"


def get_side_effects(drug_name: str, db_path: Path = DB_PATH) -> list[dict]:
    """Verilen ilacın bilinen yan etkilerini ve sıklıklarını liste olarak döner."""
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cur = conn.cursor()

    query = """
        SELECT
            s.side_effect_name,
            s.frequency_desc,
            s.freq_lower,
            s.freq_upper
        FROM drugs d
        JOIN side_effects s ON d.stitch_id = s.stitch_id
        WHERE LOWER(d.drug_name) = LOWER(?)
        ORDER BY (s.freq_upper IS NULL), s.freq_upper DESC, s.side_effect_name ASC
    """

    rows = cur.execute(query, (drug_name.strip(),)).fetchall()
    conn.close()

    return [
        {
            "side_effect": row["side_effect_name"],
            "frequency": row["frequency_desc"] or "unknown",
            "freq_lower": row["freq_lower"],
            "freq_upper": row["freq_upper"],
        }
        for row in rows
    ]


if __name__ == "__main__":
    drug = input("İlaç adı girin (örn. aspirin): ").strip()
    results = get_side_effects(drug)

    if not results:
        print(f"'{drug}' için kayıt bulunamadı.")
    else:
        print(f"\n'{drug}' için {len(results)} yan etki bulundu (ilk 20):\n")
        for item in results[:20]:
            print(f"- {item['side_effect']} (frequency: {item['frequency']})")