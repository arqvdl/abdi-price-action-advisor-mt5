//+------------------------------------------------------------------+
//|                                               VPatternEngine.mqh |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property strict

#include "Defines.mqh"

//+------------------------------------------------------------------+
//| موتور جستجوگر و تحلیلگر بهینه‌شده ستاپ ۲: الگوی V ریورسال         |
//+------------------------------------------------------------------+
class CVPatternEngine
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;
   int             m_atrHandle;

public:
   CVPatternEngine() : m_symbol(""), m_tf(PERIOD_CURRENT), m_atrHandle(INVALID_HANDLE) {}
   ~CVPatternEngine() {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, int atrHandle)
   {
      m_symbol    = symbol;
      m_tf        = tf;
      m_atrHandle = atrHandle;
   }

   bool ScanBar(const MqlRates &rates[], int idx, ENUM_TIMEFRAMES tf, PriceActionSetup &setup, bool sessionOk = true)
   {
      ZeroMemory(setup);
      setup.name            = "۲. الگوی V ریورسال";
      setup.stratType       = STRAT_VPATTERN;
      setup.direction       = DIR_NONE;
      setup.grade           = GRADE_NONE;
      setup.score           = 0;
      setup.sessionPassed   = sessionOk;
      setup.isTriggered     = false;

      if(idx + 15 >= ArraySize(rates)) return false;

      double atrValue = 0.0;
      if(m_atrHandle != INVALID_HANDLE)
      {
         double atrBuffer[];
         ArraySetAsSeries(atrBuffer, true);
         if(CopyBuffer(m_atrHandle, 0, idx, 2, atrBuffer) >= 1)
            atrValue = atrBuffer[0];
      }

      // ۱. شناسایی ترند و تخلیه کلیمکس (Climactic Exhaustion) قبل از ریورسال
      double swingHigh = rates[idx+4].high;
      double swingLow  = rates[idx+4].low;
      int trendBarCount = 0;

      for(int i = idx + 5; i < idx + 14; i++)
      {
         if(rates[i].high > swingHigh) swingHigh = rates[i].high;
         if(rates[i].low  < swingLow)  swingLow  = rates[i].low;
         if(rates[i].close != rates[i].open) trendBarCount++;
      }

      // شکست پرشتاب سقف یا کف ترند قبل (V-Reversal)
      bool brokeHigh = (rates[idx+2].close > swingHigh || rates[idx+1].close > swingHigh);
      bool brokeLow  = (rates[idx+2].close < swingLow  || rates[idx+1].close < swingLow);

      setup.trendConfirmed = (brokeHigh || brokeLow);
      if(!setup.trendConfirmed) return false;

      // ۲. بررسی کیفیت سیگنال‌بار (کندل چرخشی یا پین‌بار پرایس‌اکشن)
      double barRange = rates[idx+1].high - rates[idx+1].low;
      if(barRange <= 0) return false;

      bool pinbarBull = (rates[idx+1].close >= rates[idx+1].open && 
                        (rates[idx+1].open - rates[idx+1].low) >= barRange * 0.40);

      bool pinbarBear = (rates[idx+1].close <= rates[idx+1].open && 
                        (rates[idx+1].high - rates[idx+1].open) >= barRange * 0.40);

      setup.signalBarValid = (pinbarBull || pinbarBear || brokeHigh || brokeLow);
      if(!setup.signalBarValid) return false;

      // ۳. نسبت بادی کی‌بار به رنج کندل (Body/Range >= 60%)
      double keyRange = rates[idx].high - rates[idx].low;
      double keyBody  = MathAbs(rates[idx].close - rates[idx].open);
      bool decisiveKeyBar = (keyRange > 0 && (keyBody / keyRange) >= 0.60);

      // ۴. بافر متحرک ATR برای استاپ‌لاس
      double minPointBuf = (tf == PERIOD_M1) ? 1 * _Point : ((tf == PERIOD_M5) ? 2 * _Point : 4 * _Point);
      double slAtrBuffer = (atrValue > 0) ? MathMax(minPointBuf, atrValue * 0.25) : (minPointBuf * 1.5);

      if(brokeHigh)
      {
         // شرط تاییدیه کی‌بار صعودی با بسته شدن بالای سطح شکست
         setup.keyBarConfirmed = (rates[idx].close > rates[idx].open && rates[idx].close > rates[idx+1].high && decisiveKeyBar);
         setup.filterPassed    = (rates[idx].close > swingHigh); // بادی زیر لول بریک نرود

         if(rates[idx].close > rates[idx+1].high && setup.filterPassed)
         {
            setup.direction   = DIR_BUY;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx].close;
            setup.slPrice     = MathMin(rates[idx+1].low, rates[idx].low) - slAtrBuffer;
            setup.riskPoints  = setup.entryPrice - setup.slPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice + setup.riskPoints;
            setup.tp2Price    = setup.entryPrice + (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_BUY, pinbarBull, rates[idx].close - swingHigh, barRange, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }
      else if(brokeLow)
      {
         setup.keyBarConfirmed = (rates[idx].close < rates[idx].open && rates[idx].close < rates[idx+1].low && decisiveKeyBar);
         setup.filterPassed    = (rates[idx].close < swingLow);

         if(rates[idx].close < rates[idx+1].low && setup.filterPassed)
         {
            setup.direction   = DIR_SELL;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx].close;
            setup.slPrice     = MathMax(rates[idx+1].high, rates[idx].high) + slAtrBuffer;
            setup.riskPoints  = setup.slPrice - setup.entryPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice - setup.riskPoints;
            setup.tp2Price    = setup.entryPrice - (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_SELL, pinbarBear, swingLow - rates[idx].close, barRange, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }

      return false;
   }

private:
   int CalculateScore(const MqlRates &rates[], int idx, ENUM_SIGNAL_DIR dir, bool perfectPin, double breakoutDistance, double signalRange, bool decisiveKeyBar)
   {
      int score = 50;

      // ۱. کیفیت پین‌بار یا کندل معکوس‌کننده (+۱۵ امتیاز)
      if(perfectPin) score += 15;

      // ۲. قدرت تثبیت فراتر از سطح شکست (+۱۵ امتیاز)
      if(breakoutDistance > 0 && signalRange > 0 && (breakoutDistance / signalRange) >= 0.28)
         score += 15;
      else if(breakoutDistance > 0)
         score += 8;

      // ۳. نسبت بادی کی‌بار به رنج کندل (تاییدیه پول هوشمند) (+۱۰ امتیاز)
      if(decisiveKeyBar) score += 10;

      // ۴. عدم وجود شدوی مخالف در کی‌بار (+۱۰ امتیاز)
      double keyRange = rates[idx].high - rates[idx].low;
      if(keyRange > 0)
      {
         if(dir == DIR_BUY && (rates[idx].high - rates[idx].close) / keyRange <= 0.20) score += 10;
         else if(dir == DIR_SELL && (rates[idx].close - rates[idx].low) / keyRange <= 0.20) score += 10;
      }

      if(score > 100) score = 100;
      return score;
   }

   ENUM_SETUP_GRADE ScoreToGrade(int score)
   {
      if(score >= 80) return GRADE_A;
      if(score >= 65) return GRADE_B;
      return GRADE_C;
   }
};
