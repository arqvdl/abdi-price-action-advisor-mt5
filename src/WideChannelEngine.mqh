//+------------------------------------------------------------------+
//|                                           WideChannelEngine.mqh |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property strict

#include "Defines.mqh"

//+------------------------------------------------------------------+
//| موتور جستجوگر و تحلیلگر بهینه‌شده ستاپ ۳: کانال واید و هانت      |
//+------------------------------------------------------------------+
class CWideChannelEngine
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;
   int             m_atrHandle;

public:
   CWideChannelEngine() : m_symbol(""), m_tf(PERIOD_CURRENT), m_atrHandle(INVALID_HANDLE) {}
   ~CWideChannelEngine() {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, int atrHandle)
   {
      m_symbol    = symbol;
      m_tf        = tf;
      m_atrHandle = atrHandle;
   }

   bool ScanBar(const MqlRates &rates[], int idx, ENUM_TIMEFRAMES tf, PriceActionSetup &setup, bool sessionOk = true)
   {
      ZeroMemory(setup);
      setup.name            = "۳. کانال واید (هانت)";
      setup.stratType       = STRAT_WIDECHANNEL;
      setup.direction       = DIR_NONE;
      setup.grade           = GRADE_NONE;
      setup.score           = 0;
      setup.sessionPassed   = sessionOk;
      setup.isTriggered     = false;

      if(idx + 18 >= ArraySize(rates)) return false;

      double atrValue = 0.0;
      if(m_atrHandle != INVALID_HANDLE)
      {
         double atrBuffer[];
         ArraySetAsSeries(atrBuffer, true);
         if(CopyBuffer(m_atrHandle, 0, idx, 2, atrBuffer) >= 1)
            atrValue = atrBuffer[0];
      }

      // ۱. شناسایی سوئینگ‌های عریض کانال واید
      double prevLow  = rates[idx+6].low;
      double prevHigh = rates[idx+6].high;
      for(int i = idx + 7; i < idx + 15; i++)
      {
         if(rates[i].high > prevHigh) prevHigh = rates[i].high;
         if(rates[i].low  < prevLow)  prevLow  = rates[i].low;
      }

      double barRange = rates[idx+1].high - rates[idx+1].low;
      if(barRange <= 0) return false;

      // حداقل عمق نفوذ شدوی هانت (فیلتر ۴: حداقل ۳ تا ۸ پوینت بر اساس تایم‌فریم)
      double minHuntPoints = (tf == PERIOD_M1) ? 2 * _Point : ((tf == PERIOD_M5) ? 3 * _Point : 6 * _Point);
      if(atrValue > 0) minHuntPoints = MathMax(minHuntPoints, atrValue * 0.15);

      double huntDistLow  = prevLow - rates[idx+1].low;
      double huntDistHigh = rates[idx+1].high - prevHigh;

      // هانت کف یا سقف توسط شدوی نفوذی کافی و بازگشت کلوز به داخل لول (Liquidity Grab / Spring & Upthrust)
      bool huntedLow  = (huntDistLow >= minHuntPoints && rates[idx+1].close > prevLow);
      bool huntedHigh = (huntDistHigh >= minHuntPoints && rates[idx+1].close < prevHigh);

      setup.trendConfirmed = (huntedLow || huntedHigh);
      if(!setup.trendConfirmed) return false;

      setup.signalBarValid = true;

      double totalChannelWave = prevHigh - prevLow;
      double minPointBuf = (tf == PERIOD_M1) ? 1 * _Point : ((tf == PERIOD_M5) ? 2 * _Point : 4 * _Point);
      double slAtrBuffer = (atrValue > 0) ? MathMax(minPointBuf, atrValue * 0.25) : (minPointBuf * 1.5);

      // نسبت بادی کی‌بار به رنج کندل (Body/Range >= 60%)
      double keyRange = rates[idx].high - rates[idx].low;
      double keyBody  = MathAbs(rates[idx].close - rates[idx].open);
      bool decisiveKeyBar = (keyRange > 0 && (keyBody / keyRange) >= 0.60);

      if(huntedLow)
      {
         // تاییدیه کی‌بار صعودی
         bool keyBarCross = (rates[idx].close > rates[idx].open && rates[idx].close > rates[idx+1].high);
         setup.keyBarConfirmed = (keyBarCross && decisiveKeyBar);

         // فیلتر عمق اصلاح بهینه (عدم نفوذ بیش از ۶۲ درصد کانال - گلدن پاکت)
         double depthRatio = (totalChannelWave > 0) ? ((rates[idx].close - rates[idx+1].low) / totalChannelWave) : 1.0;
         setup.filterPassed = (depthRatio <= 0.62);

         if(keyBarCross && setup.filterPassed)
         {
            setup.direction   = DIR_BUY;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx].close;
            setup.slPrice     = rates[idx+1].low - slAtrBuffer;
            setup.riskPoints  = setup.entryPrice - setup.slPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice + setup.riskPoints;
            setup.tp2Price    = setup.entryPrice + (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_BUY, huntDistLow, depthRatio, barRange, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }
      else if(huntedHigh)
      {
         bool keyBarCross = (rates[idx].close < rates[idx].open && rates[idx].close < rates[idx+1].low);
         setup.keyBarConfirmed = (keyBarCross && decisiveKeyBar);

         double depthRatio = (totalChannelWave > 0) ? ((rates[idx+1].high - rates[idx].close) / totalChannelWave) : 1.0;
         setup.filterPassed = (depthRatio <= 0.62);

         if(keyBarCross && setup.filterPassed)
         {
            setup.direction   = DIR_SELL;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx].close;
            setup.slPrice     = rates[idx+1].high + slAtrBuffer;
            setup.riskPoints  = setup.slPrice - setup.entryPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice - setup.riskPoints;
            setup.tp2Price    = setup.entryPrice - (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_SELL, huntDistHigh, depthRatio, barRange, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }

      return false;
   }

private:
   int CalculateScore(const MqlRates &rates[], int idx, ENUM_SIGNAL_DIR dir, double huntDistance, double depthRatio, double barRange, bool decisiveKeyBar)
   {
      int score = 50;

      // ۱. عمق نفوذ شدوی هانت استاپ‌ها (+۱۵ امتیاز)
      if(huntDistance > 0 && barRange > 0 && (huntDistance / barRange) >= 0.25)
         score += 15;
      else if(huntDistance > 0)
         score += 8;

      // ۲. عمق اصلاح بهینه در گلدن پاکت ۴۰ تا ۵۵ درصد کانال (+۱۵ امتیاز)
      if(depthRatio >= 0.40 && depthRatio <= 0.55)
         score += 15;
      else if(depthRatio <= 0.62)
         score += 8;

      // ۳. نسبت بادی کی‌بار به رنج کندل (تاییدیه پول هوشمند) (+۱۰ امتیاز)
      if(decisiveKeyBar) score += 10;

      // ۴. عدم وجود شدوی مخالف بیش از ۲۰٪ در کی‌بار (+۱۰ امتیاز)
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
