//+------------------------------------------------------------------+
//|                                     Abdi_PriceAction_Master.mq5 |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property version   "5.50"
#property strict
#property indicator_chart_window

//--- گنجاندن ماژول‌های مجزا و موتورهای اختصاصی
#include "Defines.mqh"
#include "PullbackEngine.mqh"
#include "VPatternEngine.mqh"
#include "WideChannelEngine.mqh"
#include "DashboardGUI.mqh"

//--- ورودی‌های تنظیمات عمومی و تلگرام
input group "=== تنظیمات تلگرام ==="
input bool     InpUseTelegram       = true;                        // فعال‌سازی ارسال هشدار به تلگرام
input string   InpTelegramBotToken  = "123456789:YOUR_BOT_TOKEN";  // توکن بات تلگرام
input string   InpTelegramChatID    = "-1001234567890";            // چت آیدی تلگرام

input group "=== تنظیمات اسکن گذشته و نشان‌گذاری چارت ==="
input bool     InpScanHistory       = true;                        // اسکن خودکار گذشته چارت در ۳۰ روز اخیر
input int      InpHistoryDays       = 30;                          // تعداد روزهای اسکن گذشته چارت (پیش‌فرض: ۳۰ روز)
input bool     InpDrawTradeArrows   = true;                        // ترسیم فلش‌های ورود روی کندل‌های گذشته
input bool     InpDrawOutcomeLabels = true;                        // نمایش برچسب نتیجه معامله (WIN/LOSS)
input bool     InpDrawPriceLines    = true;                        // رسم خطوط سطوح معامله (سبز=ورود، قرمز=استاپ، زرد=تارگت)

input group "=== فیلترهای بهینه‌ساز جدید (گزارش تحلیلی) ==="
input bool     InpUseSessionFilter  = false;                       // فعال‌سازی فیلتر سشن‌های پرحجم (لندن و نیویورک)
input int      InpSessionStartHour  = 7;                           // ساعت شروع سشن معاملاتی (GMT/سرور)
input int      InpSessionEndHour    = 20;                          // ساعت پایان سشن معاملاتی (GMT/سرور)
input int      InpATRPeriod         = 14;                          // دوره اندیکاتور ATR برای بافر پویای استاپ‌لاس

input group "=== تنظیمات رنگ خطوط سطوح معامله ==="
input color    InpColorEntry        = clrLimeGreen;                // رنگ خط ورود (Entry - سبز)
input color    InpColorSL           = clrCrimson;                  // رنگ خط حد ضرر (SL - قرمز)
input color    InpColorTP1          = clrGold;                     // رنگ خط حد سود اول (TP1 - زرد)
input color    InpColorTP2          = clrYellow;                   // رنگ خط حد سود دوم (TP2 - زرد)

//--- متغیرهای کنترلی استراتژی‌ها و فیلتر گریدها (کنترل با دکمه‌های روی چارت)
bool g_EnableStrat1 = true; // ستاپ ۱: پولبک کانال تایت
bool g_EnableStrat2 = true; // ستاپ ۲: الگوی V ریورسال
bool g_EnableStrat3 = true; // ستاپ ۳: کانال واید و هانت

bool g_EnableGradeA = true; // نمایش و فیلتر گرید A (بالاترین وین‌ریت)
bool g_EnableGradeB = true; // نمایش و فیلتر گرید B
bool g_EnableGradeC = true; // نمایش و فیلتر گرید C

// نمونه موتورهای اختصاصی هر ستاپ
CPullbackEngine    g_pullbackEngine;
CVPatternEngine    g_vpatternEngine;
CWideChannelEngine g_wideChannelEngine;
CDashboardGUI      g_dashboard;

// متغیرهای وضعیت و آمار
StrategyLiveStatus g_liveStatus[3];
BacktestMetrics    g_metrics;
ENUM_TIMEFRAMES    g_currentPeriod  = PERIOD_CURRENT;
datetime           g_lastSignalTime = 0;
int                g_ema20Handle    = INVALID_HANDLE;
int                g_atrHandle      = INVALID_HANDLE;

//+------------------------------------------------------------------+
//| مقداردهی اولیه موتورها و اندیکاتورها                             |
//+------------------------------------------------------------------+
void InitEngines(ENUM_TIMEFRAMES tf)
{
   if(g_ema20Handle != INVALID_HANDLE)
   {
      IndicatorRelease(g_ema20Handle);
      g_ema20Handle = INVALID_HANDLE;
   }
   if(g_atrHandle != INVALID_HANDLE)
   {
      IndicatorRelease(g_atrHandle);
      g_atrHandle = INVALID_HANDLE;
   }

   g_ema20Handle = iMA(_Symbol, tf, 20, 0, MODE_EMA, PRICE_CLOSE);
   g_atrHandle   = iATR(_Symbol, tf, InpATRPeriod);

   g_pullbackEngine.Init(_Symbol, tf, g_ema20Handle, g_atrHandle);
   g_vpatternEngine.Init(_Symbol, tf, g_atrHandle);
   g_wideChannelEngine.Init(_Symbol, tf, g_atrHandle);

   // تنظیم نام‌های وضعیت زنده
   g_liveStatus[0].name      = "۱. پولبک کانال تایت";
   g_liveStatus[0].stratType = STRAT_PULLBACK;

   g_liveStatus[1].name      = "۲. الگوی V ریورسال";
   g_liveStatus[1].stratType = STRAT_VPATTERN;

   g_liveStatus[2].name      = "۳. کانال واید (هانت)";
   g_liveStatus[2].stratType = STRAT_WIDECHANNEL;
}

//+------------------------------------------------------------------+
//| بررسی فعال بودن سشن پرحجم معاملاتی                               |
//+------------------------------------------------------------------+
bool IsSessionAllowed(datetime time)
{
   if(!InpUseSessionFilter) return true;
   MqlDateTime dt;
   TimeToStruct(time, dt);
   return (dt.hour >= InpSessionStartHour && dt.hour <= InpSessionEndHour);
}

//+------------------------------------------------------------------+
//| دریافت مقدار ATR فعلی چارت                                       |
//+------------------------------------------------------------------+
double GetCurrentATR()
{
   if(g_atrHandle == INVALID_HANDLE) return 0.0;
   double atrBuf[];
   ArraySetAsSeries(atrBuf, true);
   if(CopyBuffer(g_atrHandle, 0, 0, 1, atrBuf) >= 1)
      return atrBuf[0];
   return 0.0;
}

//+------------------------------------------------------------------+
//| رسم خطوط چهارگانه سطوح معامله (سبز=ورود، قرمز=استاپ، ۲ زرد=تارگت) |
//+------------------------------------------------------------------+
void DrawTradeLevelLines(string id, datetime startTime, datetime endTime, double entry, double sl, double tp1, double tp2, ENUM_SETUP_GRADE grade, string dir)
{
   if(!InpDrawPriceLines) return;

   if(endTime <= startTime)
      endTime = startTime + PeriodSeconds(Period()) * 12;

   string nameEntry = "PA_Line_" + id + "_E";
   string nameSL    = "PA_Line_" + id + "_SL";
   string nameTP1   = "PA_Line_" + id + "_TP1";
   string nameTP2   = "PA_Line_" + id + "_TP2";

   // ۱. خط سبز روی نقطه ورود (Entry)
   ObjectCreate(0, nameEntry, OBJ_TREND, 0, startTime, entry, endTime, entry);
   ObjectSetInteger(0, nameEntry, OBJPROP_COLOR, InpColorEntry);
   ObjectSetInteger(0, nameEntry, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, nameEntry, OBJPROP_RAY_RIGHT, false);
   ObjectSetString(0, nameEntry, OBJPROP_TEXT, "E (" + GradeToShortString(grade) + "): " + DoubleToString(entry, _Digits));

   // ۲. خط قرمز روی محل حد ضرر با بافر پویا (Stop Loss)
   ObjectCreate(0, nameSL, OBJ_TREND, 0, startTime, sl, endTime, sl);
   ObjectSetInteger(0, nameSL, OBJPROP_COLOR, InpColorSL);
   ObjectSetInteger(0, nameSL, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, nameSL, OBJPROP_RAY_RIGHT, false);
   ObjectSetString(0, nameSL, OBJPROP_TEXT, "SL (ATR): " + DoubleToString(sl, _Digits));

   // ۳. خط زرد اول روی حد سود اول (TP1 - 1R)
   ObjectCreate(0, nameTP1, OBJ_TREND, 0, startTime, tp1, endTime, tp1);
   ObjectSetInteger(0, nameTP1, OBJPROP_COLOR, InpColorTP1);
   ObjectSetInteger(0, nameTP1, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, nameTP1, OBJPROP_RAY_RIGHT, false);
   ObjectSetString(0, nameTP1, OBJPROP_TEXT, "TP1 (1R): " + DoubleToString(tp1, _Digits));

   // ۴. خط زرد دوم روی حد سود دوم (TP2 - 2R)
   ObjectCreate(0, nameTP2, OBJ_TREND, 0, startTime, tp2, endTime, tp2);
   ObjectSetInteger(0, nameTP2, OBJPROP_COLOR, InpColorTP2);
   ObjectSetInteger(0, nameTP2, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, nameTP2, OBJPROP_RAY_RIGHT, false);
   ObjectSetString(0, nameTP2, OBJPROP_TEXT, "TP2 (2R): " + DoubleToString(tp2, _Digits));
}

//+------------------------------------------------------------------+
//| اسکن خودکار و کامل گذشته ۳۰ روز بدون محدودیت ۲ ترید در روز       |
//+------------------------------------------------------------------+
void ScanHistoricalBars(ENUM_TIMEFRAMES tf, int historyDays)
{
   if(!InpScanHistory) return;

   // پاکسازی خطوط و فلش‌های قبلی چارت
   ObjectsDeleteAll(0, "PA_Hist_");
   ObjectsDeleteAll(0, "PA_Line_");

   // محاسبه داینامیک تعداد کندل‌های ۳۰ روز متناسب با تایم‌فریم چارت (M1, M5, M15)
   int secondsInDay = 86400;
   int tfSec        = PeriodSeconds(tf);
   int barsNeeded   = (historyDays * secondsInDay) / tfSec;

   int maxBars = Bars(_Symbol, tf) - 10;
   if(barsNeeded > maxBars) barsNeeded = maxBars;
   if(barsNeeded > 15000)   barsNeeded = 15000;
   if(barsNeeded < 50)      return;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(_Symbol, tf, 0, barsNeeded, rates);
   if(copied < 50) return;

   // ریست مقادیر آماری ۳۰ روزه
   ZeroMemory(g_metrics);

   // اسکن تمام کندل‌های ۳۰ روز اخیر (بدون محدودیت تعداد ترید در روز - طبق درخواست کاربر)
   for(int i = copied - 20; i >= 1; i--)
   {
      bool sessionOk = IsSessionAllowed(rates[i].time);
      if(InpUseSessionFilter && !sessionOk) continue;

      PriceActionSetup setup;
      bool found = false;

      // جستجو توسط موتورهای ۳ گانه با فیلترهای ارتقایافته
      if(g_EnableStrat1 && g_pullbackEngine.ScanBar(rates, i, tf, setup, sessionOk)) found = true;
      else if(g_EnableStrat2 && g_vpatternEngine.ScanBar(rates, i, tf, setup, sessionOk)) found = true;
      else if(g_EnableStrat3 && g_wideChannelEngine.ScanBar(rates, i, tf, setup, sessionOk)) found = true;

      if(found)
      {
         // اعمال فیلتر دکمه‌های گرید A, B, C
         if(setup.grade == GRADE_A && !g_EnableGradeA) continue;
         if(setup.grade == GRADE_B && !g_EnableGradeB) continue;
         if(setup.grade == GRADE_C && !g_EnableGradeC) continue;

         bool hitTP1 = false;
         bool hitTP2 = false;
         bool hitSL  = false;
         int  exitBar = i - 1;

         // شبیه‌سازی سرانجام معامله در کندل‌های بعدی
         for(int j = i - 1; j >= 0; j--)
         {
            if(setup.direction == DIR_BUY)
            {
               if(rates[j].low <= setup.slPrice)
               {
                  hitSL = true;
                  exitBar = j;
                  break;
               }
               if(rates[j].high >= setup.tp1Price && !hitTP1)
               {
                  hitTP1 = true;
               }
               if(rates[j].high >= setup.tp2Price)
               {
                  hitTP2 = true;
                  exitBar = j;
                  break;
               }
            }
            else if(setup.direction == DIR_SELL)
            {
               if(rates[j].high >= setup.slPrice)
               {
                  hitSL = true;
                  exitBar = j;
                  break;
               }
               if(rates[j].low <= setup.tp1Price && !hitTP1)
               {
                  hitTP1 = true;
               }
               if(rates[j].low <= setup.tp2Price)
               {
                  hitTP2 = true;
                  exitBar = j;
                  break;
               }
            }
         }

         // ثبت آماری
         g_metrics.totalSignals++;
         if(setup.grade == GRADE_A) g_metrics.countA++;
         else if(setup.grade == GRADE_B) g_metrics.countB++;
         else if(setup.grade == GRADE_C) g_metrics.countC++;

         color arrowColor   = clrSilver;
         string outcomeText = "";

         if(hitTP1 || hitTP2)
         {
            g_metrics.winsTP1++;
            if(hitTP2) g_metrics.winsTP2++;
            g_metrics.totalR += (hitTP2 ? 2.0 : 1.0);
            arrowColor = clrLimeGreen;
            outcomeText = hitTP2 ? "WIN (TP2: 2R)" : "WIN (TP1: 1R)";

            if(setup.grade == GRADE_A) g_metrics.winsA++;
            else if(setup.grade == GRADE_B) g_metrics.winsB++;
            else if(setup.grade == GRADE_C) g_metrics.winsC++;
         }
         else if(hitSL)
         {
            g_metrics.losses++;
            g_metrics.totalR -= 1.0;
            arrowColor = clrCrimson;
            outcomeText = "LOSS (SL: -1R)";
         }
         else
         {
            outcomeText = "OPEN";
            arrowColor  = clrGold;
         }

         datetime entryTime = rates[i].time;
         datetime exitTime  = (exitBar >= 0) ? rates[exitBar].time : (entryTime + PeriodSeconds(tf) * 10);

         // ۱. رسم فلش ورود
         if(InpDrawTradeArrows)
         {
            string arrowName = "PA_Hist_Arrow_" + IntegerToString(entryTime);
            if(setup.direction == DIR_BUY)
            {
               ObjectCreate(0, arrowName, OBJ_ARROW_BUY, 0, entryTime, rates[i].low - 4 * _Point);
               ObjectSetInteger(0, arrowName, OBJPROP_COLOR, arrowColor);
               ObjectSetInteger(0, arrowName, OBJPROP_WIDTH, 2);
            }
            else
            {
               ObjectCreate(0, arrowName, OBJ_ARROW_SELL, 0, entryTime, rates[i].high + 4 * _Point);
               ObjectSetInteger(0, arrowName, OBJPROP_COLOR, arrowColor);
               ObjectSetInteger(0, arrowName, OBJPROP_WIDTH, 2);
            }
         }

         // ۲. رسم برچسب متن ستاپ همراه با گرید (A, B, C)، اسکور و نتیجه معامله
         if(InpDrawOutcomeLabels)
         {
            string textName = "PA_Hist_Lbl_" + IntegerToString(entryTime);
            double yPos = (setup.direction == DIR_BUY) ? (rates[i].low - 12 * _Point) : (rates[i].high + 12 * _Point);
            ObjectCreate(0, textName, OBJ_TEXT, 0, entryTime, yPos);
            string labelDesc = StringFormat("%s [%s-%d] | %s", setup.name, GradeToShortString(setup.grade), setup.score, outcomeText);
            ObjectSetString(0, textName, OBJPROP_TEXT, labelDesc);
            ObjectSetString(0, textName, OBJPROP_FONT, "Segoe UI Bold");
            ObjectSetInteger(0, textName, OBJPROP_FONTSIZE, 8);
            ObjectSetInteger(0, textName, OBJPROP_COLOR, arrowColor);
         }

         // ۳. رسم خط سبز روی ورود، خط قرمز روی استاپ، و خطوط زرد روی TP1 و TP2
         string lineId = IntegerToString(entryTime);
         DrawTradeLevelLines(lineId, entryTime, exitTime, setup.entryPrice, setup.slPrice, setup.tp1Price, setup.tp2Price, setup.grade, DirToString(setup.direction));
      }
   }

   // محاسبه درصد وین‌ریت‌ها
   if(g_metrics.totalSignals > 0)
      g_metrics.winRate = ((double)g_metrics.winsTP1 / (double)g_metrics.totalSignals) * 100.0;
   if(g_metrics.countA > 0)
      g_metrics.winRateA = ((double)g_metrics.winsA / (double)g_metrics.countA) * 100.0;
   if(g_metrics.countB > 0)
      g_metrics.winRateB = ((double)g_metrics.winsB / (double)g_metrics.countB) * 100.0;
   if(g_metrics.countC > 0)
      g_metrics.winRateC = ((double)g_metrics.winsC / (double)g_metrics.countC) * 100.0;

   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| ارسال نوتیفیکیشن سیگنال زنده به تلگرام                          |
//+------------------------------------------------------------------+
void SendTelegramAlert(const PriceActionSetup &setup)
{
   if(!InpUseTelegram || InpTelegramBotToken == "" || InpTelegramChatID == "") return;

   string msg = StringFormat("⚡️ *سیگنال جدید پرایس‌اکشن (Master EA v5.5)*\n\n"
                             "📌 *نماد:* %s (%s)\n"
                             "🎯 *ستاپ:* %s\n"
                             "🧭 *جهت:* %s\n"
                             "⭐️ *گرید و اسکور:* %s (%d/100)\n"
                             "━━━━━━━━━━━━━━━━━━\n"
                             "🟢 *ورود (E - خط سبز):* %s\n"
                             "🔴 *حد ضرر (SL - خط قرمز):* %s\n"
                             "🟡 *حد سود ۱ (TP1 - خط زرد اول):* %s\n"
                             "🟡 *حد سود ۲ (TP2 - خط زرد دوم):* %s\n"
                             "━━━━━━━━━━━━━━━━━━\n"
                             "✅ فیلترهای کی‌بار بدنه ۶۰٪، زاویه EMA و ATR کاملاً تایید شد.",
                             _Symbol, EnumToString(Period()), setup.name, DirToString(setup.direction),
                             GradeToString(setup.grade), setup.score,
                             DoubleToString(setup.entryPrice, _Digits), DoubleToString(setup.slPrice, _Digits),
                             DoubleToString(setup.tp1Price, _Digits), DoubleToString(setup.tp2Price, _Digits));

   string url = "https://api.telegram.org/bot" + InpTelegramBotToken + "/sendMessage";
   string payload = "chat_id=" + InpTelegramChatID + "&text=" + msg + "&parse_mode=Markdown";

   char data[];
   StringToCharArray(payload, data, 0, StringLen(payload), CP_UTF8);
   ArrayResize(data, ArraySize(data) - 1);

   char result[];
   string resultHeaders;
   string headers = "Content-Type: application/x-www-form-urlencoded\r\n";
   int res = WebRequest("POST", url, headers, 3000, data, result, resultHeaders);
   if(res != 200)
   {
      Print("خطا در ارسال پیام تلگرام: کد ", res);
   }
}

//+------------------------------------------------------------------+
//| ارزیابی کندل لایو جاری و به‌روزرسانی پنل                        |
//+------------------------------------------------------------------+
void EvaluateLiveCandle()
{
   ENUM_TIMEFRAMES tf = Period();
   MqlRates currentRates[];
   ArraySetAsSeries(currentRates, true);
   if(CopyRates(_Symbol, tf, 0, 25, currentRates) < 25) return;

   bool sessionOk = IsSessionAllowed(currentRates[0].time);
   double currentAtr = GetCurrentATR();

   // به‌روزرسانی وضعیت ستاپ ۱
   PriceActionSetup s1Setup;
   g_liveStatus[0].isEnabled = g_EnableStrat1;
   if(g_EnableStrat1)
   {
      g_pullbackEngine.ScanBar(currentRates, 0, tf, s1Setup, sessionOk);
      g_liveStatus[0].trendConfirmed  = s1Setup.trendConfirmed;
      g_liveStatus[0].signalBarValid  = s1Setup.signalBarValid;
      g_liveStatus[0].keyBarConfirmed = s1Setup.keyBarConfirmed;
      g_liveStatus[0].filterPassed    = s1Setup.filterPassed;
      g_liveStatus[0].sessionPassed   = s1Setup.sessionPassed;
      g_liveStatus[0].isTriggered     = s1Setup.isTriggered;
      g_liveStatus[0].direction       = s1Setup.direction;
      g_liveStatus[0].grade           = s1Setup.grade;
      g_liveStatus[0].score           = s1Setup.score;
      g_liveStatus[0].entry           = s1Setup.entryPrice;
      g_liveStatus[0].sl              = s1Setup.slPrice;
      g_liveStatus[0].tp1             = s1Setup.tp1Price;
      g_liveStatus[0].tp2             = s1Setup.tp2Price;
   }

   // به‌روزرسانی وضعیت ستاپ ۲
   PriceActionSetup s2Setup;
   g_liveStatus[1].isEnabled = g_EnableStrat2;
   if(g_EnableStrat2)
   {
      g_vpatternEngine.ScanBar(currentRates, 0, tf, s2Setup, sessionOk);
      g_liveStatus[1].trendConfirmed  = s2Setup.trendConfirmed;
      g_liveStatus[1].signalBarValid  = s2Setup.signalBarValid;
      g_liveStatus[1].keyBarConfirmed = s2Setup.keyBarConfirmed;
      g_liveStatus[1].filterPassed    = s2Setup.filterPassed;
      g_liveStatus[1].sessionPassed   = s2Setup.sessionPassed;
      g_liveStatus[1].isTriggered     = s2Setup.isTriggered;
      g_liveStatus[1].direction       = s2Setup.direction;
      g_liveStatus[1].grade           = s2Setup.grade;
      g_liveStatus[1].score           = s2Setup.score;
      g_liveStatus[1].entry           = s2Setup.entryPrice;
      g_liveStatus[1].sl              = s2Setup.slPrice;
      g_liveStatus[1].tp1             = s2Setup.tp1Price;
      g_liveStatus[1].tp2             = s2Setup.tp2Price;
   }

   // به‌روزرسانی وضعیت ستاپ ۳
   PriceActionSetup s3Setup;
   g_liveStatus[2].isEnabled = g_EnableStrat3;
   if(g_EnableStrat3)
   {
      g_wideChannelEngine.ScanBar(currentRates, 0, tf, s3Setup, sessionOk);
      g_liveStatus[2].trendConfirmed  = s3Setup.trendConfirmed;
      g_liveStatus[2].signalBarValid  = s3Setup.signalBarValid;
      g_liveStatus[2].keyBarConfirmed = s3Setup.keyBarConfirmed;
      g_liveStatus[2].filterPassed    = s3Setup.filterPassed;
      g_liveStatus[2].sessionPassed   = s3Setup.sessionPassed;
      g_liveStatus[2].isTriggered     = s3Setup.isTriggered;
      g_liveStatus[2].direction       = s3Setup.direction;
      g_liveStatus[2].grade           = s3Setup.grade;
      g_liveStatus[2].score           = s3Setup.score;
      g_liveStatus[2].entry           = s3Setup.entryPrice;
      g_liveStatus[2].sl              = s3Setup.slPrice;
      g_liveStatus[2].tp1             = s3Setup.tp1Price;
      g_liveStatus[2].tp2             = s3Setup.tp2Price;
   }

   // رندر پنل و دکمه‌ها
   g_dashboard.Render(g_EnableStrat1, g_EnableStrat2, g_EnableStrat3, 
                      g_EnableGradeA, g_EnableGradeB, g_EnableGradeC, 
                      sessionOk, currentAtr,
                      g_liveStatus, g_metrics);

   // بررسی صدور سیگنال لایو
   datetime barTime = iTime(_Symbol, tf, 0);
   PriceActionSetup triggeredSetups[3];
   triggeredSetups[0] = s1Setup;
   triggeredSetups[1] = s2Setup;
   triggeredSetups[2] = s3Setup;

   for(int i = 0; i < 3; i++)
   {
      if(triggeredSetups[i].isTriggered && barTime != g_lastSignalTime)
      {
         // بررسی فیلتر گرید
         if(triggeredSetups[i].grade == GRADE_A && !g_EnableGradeA) continue;
         if(triggeredSetups[i].grade == GRADE_B && !g_EnableGradeB) continue;
         if(triggeredSetups[i].grade == GRADE_C && !g_EnableGradeC) continue;

         g_lastSignalTime = barTime;

         // رسم خطوط سطوح زنده روی چارت (سبز=ورود، قرمز=استاپ، زردها=تارگت)
         string liveId = "Live_" + IntegerToString(barTime);
         datetime forwardTime = barTime + PeriodSeconds(tf) * 15;
         DrawTradeLevelLines(liveId, barTime, forwardTime, 
                             triggeredSetups[i].entryPrice, 
                             triggeredSetups[i].slPrice, 
                             triggeredSetups[i].tp1Price, 
                             triggeredSetups[i].tp2Price, 
                             triggeredSetups[i].grade, 
                             DirToString(triggeredSetups[i].direction));

         // ارسال هشدار تلگرام
         SendTelegramAlert(triggeredSetups[i]);
         break;
      }
   }
}

//+------------------------------------------------------------------+
//| رویداد اولیه اجرای اکسپرت                                       |
//+------------------------------------------------------------------+
int OnInit()
{
   Print("اکسپرت مستر پرایس‌اکشن عبدی و ال‌بروکس (نسخه ۵.۵۰ بهینه‌شده) بارگذاری شد.");

   g_currentPeriod = Period();
   InitEngines(g_currentPeriod);

   // اسکن ۳۰ روز گذشته بر مبنای تایم چارت فعال
   ScanHistoricalBars(g_currentPeriod, InpHistoryDays);
   EvaluateLiveCandle();

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| رویداد حذف اکسپرت و پاکسازی چارت                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(g_ema20Handle != INVALID_HANDLE)
   {
      IndicatorRelease(g_ema20Handle);
      g_ema20Handle = INVALID_HANDLE;
   }
   if(g_atrHandle != INVALID_HANDLE)
   {
      IndicatorRelease(g_atrHandle);
      g_atrHandle = INVALID_HANDLE;
   }

   g_dashboard.Clear();
   ObjectsDeleteAll(0, "PA_");
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| رویداد هر تیک قیمتی                                              |
//+------------------------------------------------------------------+
void OnTick()
{
   // بررسی تغییر احتمالی تایم‌فریم چارت
   if(g_currentPeriod != Period())
   {
      g_currentPeriod = Period();
      InitEngines(g_currentPeriod);
      ScanHistoricalBars(g_currentPeriod, InpHistoryDays);
   }

   EvaluateLiveCandle();
}

//+------------------------------------------------------------------+
//| مدیریت رویدادهای کلیک روی دکمه‌ها و تغییر تایم‌فریم چارت         |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   // ۱. رویداد کلیک روی دکمه‌های پنل
   if(id == CHARTEVENT_OBJECT_CLICK)
   {
      bool needRefresh = false;

      // دکمه‌های استراتژی
      if(sparam == "PA_Btn_Strat1")
      {
         g_EnableStrat1 = !g_EnableStrat1;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }
      else if(sparam == "PA_Btn_Strat2")
      {
         g_EnableStrat2 = !g_EnableStrat2;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }
      else if(sparam == "PA_Btn_Strat3")
      {
         g_EnableStrat3 = !g_EnableStrat3;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }
      // دکمه‌های اسکور و گرید
      else if(sparam == "PA_Btn_GradeA")
      {
         g_EnableGradeA = !g_EnableGradeA;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }
      else if(sparam == "PA_Btn_GradeB")
      {
         g_EnableGradeB = !g_EnableGradeB;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }
      else if(sparam == "PA_Btn_GradeC")
      {
         g_EnableGradeC = !g_EnableGradeC;
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
         needRefresh = true;
      }

      if(needRefresh)
      {
         ScanHistoricalBars(Period(), InpHistoryDays);
         EvaluateLiveCandle();
      }
   }
   // ۲. رویداد سوئیچینگ تایم‌فریم چارت
   else if(id == CHARTEVENT_CHART_CHANGE)
   {
      if(g_currentPeriod != Period())
      {
         g_currentPeriod = Period();
         InitEngines(g_currentPeriod);
         ScanHistoricalBars(g_currentPeriod, InpHistoryDays);
         EvaluateLiveCandle();
      }
   }
}
//+------------------------------------------------------------------+
