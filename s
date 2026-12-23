import json
import datetime
import time
import os

# 1. 程式死規則：絕對不讓 AI 判斷情緒區間標籤
def get_fear_greed_label(score: int) -> str:
    if score <= 24:
        return "極度恐懼"
    elif score <= 44:
        return "恐懼"
    elif score <= 55:
        return "中性"
    elif score <= 74:
        return "貪婪"
    else:
        return "極度貪婪"

# 2. 程式死規則：自動判斷漲跌顏色 class
def get_color_class(change_str: str) -> str:
    return "down" if "-" in str(change_str) else "up"

# 3. Python 格式驗收關卡 (Validation Gate)
def validate_ai_output(data: dict) -> bool:
    try:
        stocks = data.get("focus_stocks", [])
        headlines = data.get("headlines", [])
        
        if len(stocks) != 3 or len(headlines) != 3:
            print("[驗收失敗] 項目數量不等於 3")
            return False
            
        for s in stocks:
            if not s.get("name") or len(s.get("reason", "")) > 35:
                print(f"[驗收失敗] 焦點股字數過長或缺失: {s}")
                return False
                
        for h in headlines:
            if not h.get("title") or not (20 <= len(h.get("summary", "")) <= 60):
                print(f"[驗收失敗] 頭條摘要字數不符合版面要求: {h}")
                return False
                
        return True
    except Exception as e:
        print(f"[驗收失敗] JSON 結構異常: {e}")
        return False

# 4. 呼叫 AI 並執行重試機制 (Temperature 設為 0.0)
def fetch_ai_summary_with_retry(news_text: str, schema: dict, max_retries: int = 3) -> dict:
    for attempt in range(1, max_retries + 1):
        # TODO: 在此替換為您使用的 API 呼叫 (例如 OpenAI 或 Gemini SDK)
        # 務必設定:
        #   temperature = 0.0
        #   response_format = { "type": "json_schema", "json_schema": schema }
        raw_response = call_your_llm_api(
            prompt=f"請根據以下新聞整理焦點股與頭條：\n{news_text}",
            schema=schema,
            temperature=0.0
        )
        
        parsed_data = json.loads(raw_response)
        
        if validate_ai_output(parsed_data):
            print(f"[成功] 第 {attempt} 次生成通過格式驗收！")
            return parsed_data
        
        print(f"[警告] 第 {attempt} 次生成未通過驗收，正在自動重試...")
        time.sleep(2)
        
    raise RuntimeError("連續 3 次生成皆未通過格式驗收，中止發送以避免寄出錯誤報告。")

# 5. 數據與模板分離組裝 (Data-Template Separation)
def render_final_html(market_data: dict, ai_data: dict, template_path: str = "template.html") -> str:
    with open(template_path, "r", encoding="utf-8") as f:
        html = f.read()
        
    today_str = datetime.date.today().strftime("%Y-%m-%d")
    
    stocks_html = ""
    for s in ai_data["focus_stocks"]:
        color = get_color_class(s["change"])
        stocks_html += f"""
        <div class="item-box">
          <div class="item-title">{s['name']} <span class="{color}">({s['change']})</span></div>
          <div>{s['reason']}</div>
        </div>
        """
        
    headlines_html = ""
    for i, h in enumerate(ai_data["headlines"], 1):
        headlines_html += f"""
        <div class="item-box">
          <div class="item-title">{i}. {h['title']}</div>
          <div>{h['summary']}</div>
        </div>
        """
        
    replacements = {
        "{{REPORT_DATE}}": today_str,
        "{{SP500_PRICE}}": market_data["sp500_price"],
        "{{SP500_CHANGE}}": market_data["sp500_change"],
        "{{SP500_COLOR}}": get_color_class(market_data["sp500_change"]),
        "{{NASDAQ_PRICE}}": market_data["nasdaq_price"],
        "{{NASDAQ_CHANGE}}": market_data["nasdaq_change"],
        "{{NASDAQ_COLOR}}": get_color_class(market_data["nasdaq_change"]),
        "{{HSI_PRICE}}": market_data["hsi_price"],
        "{{HSI_CHANGE}}": market_data["hsi_change"],
        "{{HSI_COLOR}}": get_color_class(market_data["hsi_change"]),
        "{{FEAR_GREED_SCORE}}": str(market_data["fg_score"]),
        "{{FEAR_GREED_LABEL}}": get_fear_greed_label(market_data["fg_score"]),
        "{{VIX_SCORE}}": str(market_data["vix_score"]),
        "{{FOCUS_STOCKS_HTML}}": stocks_html,
        "{{HEADLINES_HTML}}": headlines_html
    }
    
    for key, val in replacements.items():
        html = html.replace(key, val)
        
    return html

# 6. 產生動態郵件主旨
def get_email_subject() -> str:
    today_str = datetime.date.today().strftime("%Y-%m-%d")
    return f"[市場簡報] {today_str} 全球指數與情緒指標日報"

# 7. 轉檔為 PDF (需安裝 weasyprint: pip install weasyprint)
def export_to_pdf(html_content: str, output_filename: str = None):
    from weasyprint import HTML
    if output_filename is None:
        today_str = datetime.date.today().strftime("%Y_%m_%d")
        output_filename = f"Daily_Market_Brief_{today_str}.pdf"
    HTML(string=html_content).write_pdf(output_filename)
    print(f"[完成] PDF 已輸出至: {output_filename}")

def call_your_llm_api(prompt: str, schema: dict, temperature: float = 0.0) -> str:
    raise NotImplementedError("請在此填入您的 OpenAI 或 Gemini API 呼叫邏輯")

if __name__ == "__main__":
    with open("daily_market_brief_schema.json", "r", encoding="utf-8") as f:
        schema = json.load(f)
    print("系統準備就緒，主旨範本:", get_email_subject())
