//+------------------------------------------------------------------+
//|                                                 DashboardGUI.mqh |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property strict

#include "Defines.mqh"

//+------------------------------------------------------------------+
//| کلاس پنل حرفه‌ای مانیتورینگ و دکمه‌های کنترلی تعاملی چارت        |
//+------------------------------------------------------------------+
class CDashboardGUI
{
private:
   string m_prefix;

   void CreateLabel(string name, int x, int y, string text, color clr, string font = "Segoe UI", int fontSize = 9)
   {
      string fullName = m_prefix + name;
      if(ObjectFind(0, fullName) < 0)
      {
         ObjectCreate(0, fullName, OBJ_LABEL, 0, 0, 0);
         ObjectSetInteger(0, fullName, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, fullName, OBJPROP_YDISTANCE, y);
         ObjectSetInteger(0, fullName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetString(0, fullName, OBJPROP_FONT, font);
         ObjectSetInteger(0, fullName, OBJPROP_FONTSIZE, fontSize);
      }
      ObjectSetString(0, fullName, OBJPROP_TEXT, text);
      ObjectSetInteger(0, fullName, OBJPROP_COLOR, clr);
   }

   void CreateButton(string name, int x, int y, int xSize, int ySize, string text, bool state, color activeBg, color inactiveBg)
   {
      string fullName = m_prefix + name;
      if(ObjectFind(0, fullName) < 0)
      {
         ObjectCreate(0, fullName, OBJ_BUTTON, 0, 0, 0);
         ObjectSetInteger(0, fullName, OBJPROP_XDISTANCE, x);
         ObjectSetInteger(0, fullName, OBJPROP_YDISTANCE, y);
         ObjectSetInteger(0, fullName, OBJPROP_XSIZE, xSize);
         ObjectSetInteger(0, fullName, OBJPROP_YSIZE, ySize);
         ObjectSetInteger(0, fullName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetString(0, fullName, OBJPROP_FONT, "Segoe UI Bold");
         ObjectSetInteger(0, fullName, OBJPROP_FONTSIZE, 8);
         ObjectSetInteger(0, fullName, OBJPROP_COLOR, clrWhite);
         ObjectSetInteger(0, fullName, OBJPROP_BORDER_COLOR, C'65,80,105');
      }
      ObjectSetString(0, fullName, OBJPROP_TEXT, text);
      ObjectSetInteger(0, fullName, OBJPROP_BGCOLOR, state ? activeBg : inactiveBg);
   }

public:
   CDashboardGUI() : m_prefix("PA_") {}
   ~CDashboardGUI() { Clear(); }

   void Clear()
   {
      ObjectsDeleteAll(0, m_prefix);
      ChartRedraw(0);
   }

   // رندر کامل پنل گرافیکی و دکمه‌های کنترلی
   void Render(bool s1, bool s2, bool s3, 
               bool gA, bool gB, bool gC, 
               bool sessionActive,
               double atrValue,
               const StrategyLiveStatus &sStatus[], 
               const BacktestMetrics &metrics)
   {
      // ۱. پس‌زمینه کارت شیشه‌ای پنل
      string bgName = m_prefix + "Dashboard_BG";
      if(ObjectFind(0, bgName) < 0)
      {
         ObjectCreate(0, bgName, OBJ_RECTANGLE_LABEL, 0, 0, 0);
         ObjectSetInteger(0, bgName, OBJPROP_XDISTANCE, 18);
         ObjectSetInteger(0, bgName, OBJPROP_YDISTANCE, 22);
         ObjectSetInteger(0, bgName, OBJPROP_XSIZE, 410);
         ObjectSetInteger(0, bgName, OBJPROP_YSIZE, 465);
         ObjectSetInteger(0, bgName, OBJPROP_BGCOLOR, C'14,18,28');
         ObjectSetInteger(0, bgName, OBJPROP_BORDER_TYPE, BORDER_FLAT);
         ObjectSetInteger(0, bgName, OBJPROP_COLOR, C'40,52,75');
         ObjectSetInteger(0, bgName, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      }

      // ۲. عنوان اصلی و زیرعنوان اطلاعات چارت
      CreateLabel("Title", 30, 32, "پنل پیشرفته پرایس‌اکشن عبدی و ال‌بروکس", clrGold, "Segoe UI Bold", 10);
      string infoText = StringFormat("نماد: %s | تایم: %s | اسپرد: %d | ATR(14): %s", 
                                     _Symbol, EnumToString(Period()), 
                                     (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD), 
                                     DoubleToString(atrValue, _Digits));
      CreateLabel("SubTitle", 30, 52, infoText, clrAqua, "Segoe UI", 8);

      // نشانگر سشن معاملاتی
      string sessText = sessionActive ? "🟢 سشن فعال: لندن و نیویورک (پرحجم)" : "⚪️ سشن: آسیا یا کم‌نوسان";
      CreateLabel("SessionStatus", 30, 68, sessText, sessionActive ? clrLimeGreen : clrSilver, "Segoe UI Bold", 8);

      // ۳. ردیف اول دکمه‌ها: خاموش/روشن کردن ۳ استراتژی
      CreateButton("Btn_Strat1", 30,  88, 118, 26, s1 ? "🟢 ۱. پولبک [ON]" : "🔴 ۱. پولبک [OFF]", s1, C'22,105,45', C'100,25,25');
      CreateButton("Btn_Strat2", 154, 88, 118, 26, s2 ? "🟢 ۲. الگوی V [ON]" : "🔴 ۲. الگوی V [OFF]", s2, C'22,105,45', C'100,25,25');
      CreateButton("Btn_Strat3", 278, 88, 138, 26, s3 ? "🟢 ۳. کانال واید [ON]" : "🔴 ۳. کانال واید [OFF]", s3, C'22,105,45', C'100,25,25');

      // ۴. ردیف دوم دکمه‌ها: فیلتر کردن اسکورها / گریدهای A, B, C روی چارت
      CreateButton("Btn_GradeA", 30,  118, 118, 24, gA ? "🟢 گرید A [ON]" : "🔴 گرید A [OFF]", gA, C'18,95,70', C'90,30,30');
      CreateButton("Btn_GradeB", 154, 118, 118, 24, gB ? "🟢 گرید B [ON]" : "🔴 گرید B [OFF]", gB, C'25,75,115', C'90,30,30');
      CreateButton("Btn_GradeC", 278, 118, 138, 24, gC ? "🟢 گرید C [ON]" : "🔴 گرید C [OFF]", gC, C'95,85,25', C'90,30,30');

      // ۵. جدول پایش وضعیت شروط ۳ ستاپ در کندل جاری چارت
      int startY = 150;
      for(int i = 0; i < 3; i++)
      {
         string lblKey = "Live_Strat_" + IntegerToString(i);
         string text   = sStatus[i].name + ": ";
         string cond   = "";
         color  clr    = clrSilver;

         if(!sStatus[i].isEnabled)
         {
            cond = "[خاموش با دکمه]";
            clr  = clrGray;
         }
         else if(!sStatus[i].trendConfirmed)
            cond = "روند و EMA [Waiting]";
         else if(!sStatus[i].signalBarValid)
            cond = "سیگنال‌بار [Waiting]";
         else if(!sStatus[i].keyBarConfirmed)
            cond = "کی‌بار (بدنه ۶۰٪) [Waiting]";
         else if(!sStatus[i].filterPassed)
            cond = "فیلتر عمق [Waiting]";
         else
         {
            cond = StringFormat("تأیید شد (%s) | گرید %s (%d)", 
                                DirToString(sStatus[i].direction), 
                                GradeToShortString(sStatus[i].grade), 
                                sStatus[i].score);
            clr = ColorByGrade(sStatus[i].grade);
         }

         CreateLabel(lblKey, 30, startY + (i * 26), text + cond, clr, "Segoe UI", 9);
      }

      // ۶. جعبه آمار عملکرد ۳۰ روزه متناسب با تایم چارت فعال
      int statY = 236;
      string histHeader = StringFormat("📊 آمار ۳۰ روز اخیر تایم %s (%d ستاپ معتبر):", EnumToString(Period()), metrics.totalSignals);
      CreateLabel("Hist_Header", 30, statY, histHeader, clrWhite, "Segoe UI Bold", 9);

      string histSummary = StringFormat("وین‌ریت کل: %.1f%% | برایند: +%.1fR | برد: %d (TP2: %d) | باخت: %d",
                                        metrics.winRate, metrics.totalR, metrics.winsTP1, metrics.winsTP2, metrics.losses);
      CreateLabel("Hist_Summary", 30, statY + 22, histSummary, (metrics.winRate >= 65.0) ? clrLimeGreen : clrGold, "Segoe UI Bold", 8);

      // تفکیک گرید A, B, C
      string gradeDetailA = StringFormat("🥇 گرید A (عالی): %d ستاپ | وین‌ریت: %.1f%% (%d برد)",
                                         metrics.countA, metrics.winRateA, metrics.winsA);
      CreateLabel("Hist_GradeA", 30, statY + 44, gradeDetailA, clrSpringGreen, "Segoe UI", 8);

      string gradeDetailB = StringFormat("🥈 گرید B (خوب): %d ستاپ | وین‌ریت: %.1f%% (%d برد)",
                                         metrics.countB, metrics.winRateB, metrics.winsB);
      CreateLabel("Hist_GradeB", 30, statY + 64, gradeDetailB, clrSkyBlue, "Segoe UI", 8);

      string gradeDetailC = StringFormat("🥉 گرید C (متوسط): %d ستاپ | وین‌ریت: %.1f%% (%d برد)",
                                         metrics.countC, metrics.winRateC, metrics.winsC);
      CreateLabel("Hist_GradeC", 30, statY + 84, gradeDetailC, clrGold, "Segoe UI", 8);

      // ۷. راهنمای رنگ خطوط روی چارت
      int legY = 360;
      CreateLabel("Legend_Title", 30, legY, "راهنمای رنگ خطوط روی چارت:", clrKhaki, "Segoe UI Bold", 8);
      CreateLabel("Legend_Entry", 30, legY + 20, "🟢 خط سبز: نقطه ورود دقیق (Entry)", clrLimeGreen, "Segoe UI", 8);
      CreateLabel("Legend_SL",    30, legY + 38, "🔴 خط قرمز: حد ضرر با بافر ATR (Stop Loss)", clrCrimson, "Segoe UI", 8);
      CreateLabel("Legend_TP",    30, legY + 56, "🟡 خطوط زرد: حد سود اول (TP1 - 1R) و دوم (TP2 - 2R)", clrYellow, "Segoe UI", 8);

      ChartRedraw(0);
   }
};
