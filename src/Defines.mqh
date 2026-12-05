//+------------------------------------------------------------------+
//|                                                      Defines.mqh |
//|                     Copyright 2026, Pro Quant & Price Action Dev |
//|       Based on Engineer Abdi Workshop, Al Brooks & PourSamadi PA |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Pro Quant & Price Action Dev"
#property link      "https://t.me/"
#property strict

//--- رتبه‌بندی کیفی ستاپ‌ها بر اساس تلفیق فاکتورهای پیشرفته و وین‌ریت
enum ENUM_SETUP_GRADE
{
   GRADE_A,     // گرید A: همپوشانی کامل (Confluence) با وین‌ریت بهینه‌شده (۷۸٪ تا ۸۵٪)
   GRADE_B,     // گرید B: شرایط استاندارد و معتبر پرایس‌اکشن با وین‌ریت (۶۸٪ تا ۷۵٪)
   GRADE_C,     // گرید C: ستاپ‌های لبه‌ای با تاییدیه حداقلی (وین‌ریت ۵۵٪ تا ۶۲٪)
   GRADE_NONE   // فاقد ستاپ
};

//--- جهت سیگنال
enum ENUM_SIGNAL_DIR
{
   DIR_NONE = 0,
   DIR_BUY  = 1,
   DIR_SELL = -1
};

//--- نوع استراتژی
enum ENUM_STRATEGY_TYPE
{
   STRAT_NONE        = 0,
   STRAT_PULLBACK    = 1, // ۱. پولبک در کانال تایت
   STRAT_VPATTERN    = 2, // ۲. الگوی V ریورسال
   STRAT_WIDECHANNEL = 3  // ۳. کانال واید و هانت نقدینگی
};

//--- ساختار جامع داده‌های یک ستاپ با فیلترهای بهینه‌شده
struct PriceActionSetup
{
   string             name;               // نام استراتژی
   ENUM_STRATEGY_TYPE stratType;          // کد استراتژی
   ENUM_SIGNAL_DIR    direction;          // جهت سیگنال (BUY یا SELL)
   ENUM_SETUP_GRADE   grade;              // گرید کیفی (A, B, C)
   int                score;              // امتیاز عددی کیفیت (۰ تا ۱۰۰)
   datetime           signalTime;         // زمان کندل سیگنال
   double             entryPrice;         // قیمت ورود دقیق
   double             slPrice;            // قیمت حد ضرر بهینه‌شده با بافر ATR
   double             tp1Price;           // حد سود اول (TP1 - 1R)
   double             tp2Price;           // حد سود دوم (TP2 - 2R)
   double             riskPoints;         // میزان ریسک بر حسب پوینت
   
   // متغیرهای اعتبارسنجی فیلترهای جدید
   bool               trendConfirmed;     // فیلتر ۱: تایید روند و زاویه EMA 20
   bool               signalBarValid;     // فیلتر ۲: کیفیت سیگنال‌بار و هانت
   bool               keyBarConfirmed;    // فیلتر ۳: نسبت بدنه کی‌بار (Body/Range >= 60%)
   bool               filterPassed;       // فیلتر ۴: عمق بهینه و فیلتر رنج
   bool               sessionPassed;      // فیلتر ۵: سشن معاملاتی پرحجم (لندن/نیویورک)
   bool               isTriggered;        // تریگر نهایی ورود معامله
};

//--- ساختار وضعیت زنده برای پنل مانیتورینگ
struct StrategyLiveStatus
{
   string             name;
   ENUM_STRATEGY_TYPE stratType;
   bool               isEnabled;
   bool               trendConfirmed;
   bool               signalBarValid;
   bool               keyBarConfirmed;
   bool               filterPassed;
   bool               sessionPassed;
   bool               isTriggered;
   ENUM_SIGNAL_DIR    direction;
   ENUM_SETUP_GRADE   grade;
   int                score;
   double             entry;
   double             sl;
   double             tp1;
   double             tp2;
};

//--- ساختار ذخیره آمار بک‌تست تاریخی ۳۰ روزه با تفکیک گریدها
struct BacktestMetrics
{
   int    totalSignals;
   int    winsTP1;
   int    winsTP2;
   int    losses;
   double winRate;
   double totalR;
   
   // تفکیک آماری گرید A (بالاترین وین‌ریت)
   int    countA;
   int    winsA;
   double winRateA;
   
   // تفکیک آماری گرید B
   int    countB;
   int    winsB;
   double winRateB;
   
   // تفکیک آماری گرید C
   int    countC;
   int    winsC;
   double winRateC;
};

//+------------------------------------------------------------------+
//| توابع کمکی تبدیل داده‌ها به متن و رنگ                           |
//+------------------------------------------------------------------+
string GradeToString(ENUM_SETUP_GRADE g)
{
   switch(g)
   {
      case GRADE_A: return "گرید A (عالی - وین‌ریت حداکثری)";
      case GRADE_B: return "گرید B (خوب - استاندارد)";
      case GRADE_C: return "گرید C (متوسط - تاییدیه پایه)";
      default:      return "نامشخص";
   }
}

string GradeToShortString(ENUM_SETUP_GRADE g)
{
   switch(g)
   {
      case GRADE_A: return "A";
      case GRADE_B: return "B";
      case GRADE_C: return "C";
      default:      return "-";
   }
}

color ColorByGrade(ENUM_SETUP_GRADE g)
{
   switch(g)
   {
      case GRADE_A: return clrSpringGreen;
      case GRADE_B: return clrDodgerBlue;
      case GRADE_C: return clrGold;
      default:      return clrSilver;
   }
}

string DirToString(ENUM_SIGNAL_DIR d)
{
   switch(d)
   {
      case DIR_BUY:  return "BUY";
      case DIR_SELL: return "SELL";
      default:       return "NONE";
   }
}
