//+------------------------------------------------------------------+
//|                                               PullbackEngine.mqh |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property strict

#include "Defines.mqh"

//+------------------------------------------------------------------+
//| موتور جستجوگر و تحلیلگر بهینه‌شده ستاپ ۱: پولبک کانال تایت       |
//+------------------------------------------------------------------+
class CPullbackEngine
{
private:
   string          m_symbol;
   ENUM_TIMEFRAMES m_tf;
   int             m_emaHandle;
   int             m_atrHandle;

public:
   CPullbackEngine() : m_symbol(""), m_tf(PERIOD_CURRENT), m_emaHandle(INVALID_HANDLE), m_atrHandle(INVALID_HANDLE) {}
   ~CPullbackEngine() {}

   void Init(string symbol, ENUM_TIMEFRAMES tf, int emaHandle, int atrHandle)
   {
      m_symbol    = symbol;
      m_tf        = tf;
      m_emaHandle = emaHandle;
      m_atrHandle = atrHandle;
   }

   // ارزیابی کندل مشخص (idx) با اعمال فیلترهای بهینه‌ساز ال بروکس و پورصمدی
   bool ScanBar(const MqlRates &rates[], int idx, ENUM_TIMEFRAMES tf, PriceActionSetup &setup, bool sessionOk = true)
   {
      ZeroMemory(setup);
      setup.name            = "۱. پولبک کانال تایت";
      setup.stratType       = STRAT_PULLBACK;
      setup.direction       = DIR_NONE;
      setup.grade           = GRADE_NONE;
      setup.score           = 0;
      setup.sessionPassed   = sessionOk;
      setup.isTriggered     = false;

      if(idx + 8 >= ArraySize(rates)) return false;

      // دریافت مقادیر مووینگ اوریج ۲۰ و ATR
      double ema[];
      ArraySetAsSeries(ema, true);
      bool haveEma = false;
      if(m_emaHandle != INVALID_HANDLE)
      {
         if(CopyBuffer(m_emaHandle, 0, idx, 6, ema) >= 6)
            haveEma = true;
      }

      double atrValue = 0.0;
      if(m_atrHandle != INVALID_HANDLE)
      {
         double atrBuffer[];
         ArraySetAsSeries(atrBuffer, true);
         if(CopyBuffer(m_atrHandle, 0, idx, 2, atrBuffer) >= 1)
            atrValue = atrBuffer[0];
      }

      // ۱. بهینه‌سازی فیلتر ۱: تایید مومنتوم کانال تایت و زاویه مووینگ ۲۰
      bool bullImpulse = (rates[idx+4].close > rates[idx+4].open && 
                          rates[idx+3].close > rates[idx+3].open && 
                          rates[idx+2].close > rates[idx+2].open);

      bool bearImpulse = (rates[idx+4].close < rates[idx+4].open && 
                          rates[idx+3].close < rates[idx+3].open && 
                          rates[idx+2].close < rates[idx+2].open);

      bool emaSlopeBull = false;
      bool emaSlopeBear = false;

      if(haveEma)
      {
         // زاویه مثبت، قرارگیری قیمت بالای مووینگ و عدم کلوز کندل پولبک زیر مووینگ ۲۰
         emaSlopeBull = (rates[idx+2].close > ema[2] && ema[0] > ema[3] && rates[idx+1].close >= ema[1]);
         // زاویه منفی، قرارگیری قیمت زیر مووینگ و عدم کلوز کندل پولبک بالای مووینگ ۲۰
         emaSlopeBear = (rates[idx+2].close < ema[2] && ema[0] < ema[3] && rates[idx+1].close <= ema[1]);

         bullImpulse = (bullImpulse && emaSlopeBull);
         bearImpulse = (bearImpulse && emaSlopeBear);
      }

      setup.trendConfirmed = (bullImpulse || bearImpulse);
      if(!setup.trendConfirmed) return false;

      // ۲. بهینه‌سازی فیلتر ۵: سخت‌گیرانه‌تر شدن عمق پولبک (کمتر از ۳۰٪ به جای ۳۸٪)
      double legHigh  = MathMax(rates[idx+4].high, MathMax(rates[idx+3].high, rates[idx+2].high));
      double legLow   = MathMin(rates[idx+4].low,  MathMin(rates[idx+3].low,  rates[idx+2].low));
      double legRange = legHigh - legLow;
      double pbRange  = rates[idx+1].high - rates[idx+1].low;

      if(legRange <= 0) return false;

      double depthRatio = pbRange / legRange;
      bool validTightDepth = (depthRatio <= 0.30); // حداکثر ۳۰ درصد عمق اصلاح
      setup.filterPassed = validTightDepth;
      if(!setup.filterPassed) return false;

      setup.signalBarValid = true;

      // ۳. بهینه‌سازی فیلتر ۲: نسبت بادی کی‌بار به رنج آن (Body/Range >= 60%)
      double keyRange = rates[idx].high - rates[idx].low;
      double keyBody  = MathAbs(rates[idx].close - rates[idx].open);
      bool decisiveKeyBar = (keyRange > 0 && (keyBody / keyRange) >= 0.60);

      // ۴. بهینه‌سازی فیلتر ۶: بافر متحرک ATR برای استاپ‌لاس
      double minPointBuf = (tf == PERIOD_M1) ? 1 * _Point : ((tf == PERIOD_M5) ? 2 * _Point : 4 * _Point);
      double slAtrBuffer = (atrValue > 0) ? MathMax(minPointBuf, atrValue * 0.25) : (minPointBuf * 1.5);

      if(bullImpulse)
      {
         bool triggeredBreak = (rates[idx].high > rates[idx+1].high);
         setup.keyBarConfirmed = (triggeredBreak && decisiveKeyBar);

         if(triggeredBreak)
         {
            setup.direction   = DIR_BUY;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx+1].high + minPointBuf;
            setup.slPrice     = (tf == PERIOD_M1) ? (rates[idx+2].low - slAtrBuffer) : (rates[idx+1].low - slAtrBuffer);
            setup.riskPoints  = setup.entryPrice - setup.slPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice + setup.riskPoints;
            setup.tp2Price    = setup.entryPrice + (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_BUY, depthRatio, emaSlopeBull, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }
      else if(bearImpulse)
      {
         bool triggeredBreak = (rates[idx].low < rates[idx+1].low);
         setup.keyBarConfirmed = (triggeredBreak && decisiveKeyBar);

         if(triggeredBreak)
         {
            setup.direction   = DIR_SELL;
            setup.signalTime  = rates[idx].time;
            setup.entryPrice  = rates[idx+1].low - minPointBuf;
            setup.slPrice     = (tf == PERIOD_M1) ? (rates[idx+2].high + slAtrBuffer) : (rates[idx+1].high + slAtrBuffer);
            setup.riskPoints  = setup.slPrice - setup.entryPrice;
            if(setup.riskPoints <= 0) return false;

            setup.tp1Price    = setup.entryPrice - setup.riskPoints;
            setup.tp2Price    = setup.entryPrice - (2.0 * setup.riskPoints);
            setup.isTriggered = true;

            // محاسبه اسکور و گرید
            setup.score = CalculateScore(rates, idx, DIR_SELL, depthRatio, emaSlopeBear, decisiveKeyBar);
            setup.grade = ScoreToGrade(setup.score);
            return true;
         }
      }

      return false;
   }

private:
   int CalculateScore(const MqlRates &rates[], int idx, ENUM_SIGNAL_DIR dir, double depthRatio, bool emaStrict, bool decisiveKeyBar)
   {
      int score = 50;

      // ۱. تراز و زاویه قطعی مووینگ ۲۰ (+۱۵ امتیاز)
      if(emaStrict) score += 15;

      // ۲. عمق پولبک فوق‌العاده کم‌عرض (زیر ۲۲٪) (+۱۵ امتیاز)
      if(depthRatio <= 0.22) score += 15;
      else if(depthRatio <= 0.28) score += 8;

      // ۳. نسبت بادی به کل کندل در کی‌بار (تاییدیه ورود پول هوشمند) (+۱۰ امتیاز)
      if(decisiveKeyBar) score += 10;

      // ۴. عدم وجود شدوی مخالف بیش از ۲۰٪ رنج در سیگنال‌بار (+۱۰ امتیاز)
      double pbBarRange = rates[idx+1].high - rates[idx+1].low;
      if(pbBarRange > 0)
      {
         if(dir == DIR_BUY && (rates[idx+1].high - rates[idx+1].close) / pbBarRange <= 0.20) score += 10;
         else if(dir == DIR_SELL && (rates[idx+1].close - rates[idx+1].low) / pbBarRange <= 0.20) score += 10;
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
