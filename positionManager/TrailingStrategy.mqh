//+------------------------------------------------------------------+
//|                                             TrailingStrategy.mqh |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//|                                                 Trailing Enums   |
//+------------------------------------------------------------------+

// Trigger method selection
enum ENUM_TRIGGER_METHOD
{
   TRIGGER_FIX_TRAIL,      // Start trailing after fixed points profit
   TRIGGER_PIVOT           // Start trailing after pivot breakout
};

// Stop level calculation method
enum ENUM_LEVEL_METHOD
{
   LEVEL_FIX_STOP,        // Fixed points from current price
   LEVEL_ATR_STOP,        // ATR-based dynamic stop
   LEVEL_PIVOT_STOP       // Pivot point-based stop
};

//+------------------------------------------------------------------+
//|                                                 Trailing Inputs  |
//+------------------------------------------------------------------+

input group "==== TRAILING INPUTS ===="
input ENUM_TIMEFRAMES      InpTimeframe               = PERIOD_M1;
input ENUM_TRIGGER_METHOD  InpTriggerMethod           = TRIGGER_FIX_TRAIL;
input ENUM_LEVEL_METHOD    InpLevelMethod             = LEVEL_ATR_STOP;

input group "==== TRIGGER PARAMETERS ===="
input int                  InpTriggerPoints           = 20;
input int                  InpTrailTriggerLeftDepth   = 3;
input int                  InpTrailTriggerRightDepth  = 3;

input group "==== LEVEL PARAMETERS ===="
input int                  InpLevelPoints             = 50;
input int                  InpAtrPeriod               = 14;
input double               InpAtrMultiplier           = 2.0;
input int                  InpTrailPivotLeftDepth     = 1;
input int                  InpTrailPivotRightDepth    = 1;

//+------------------------------------------------------------------+
//|                                               CTrailing Class    |
//+------------------------------------------------------------------+

class CTrailing
{
private:
   ENUM_TIMEFRAMES      m_timeframe;
   ENUM_TRIGGER_METHOD  m_trigger_method;
   ENUM_LEVEL_METHOD    m_level_method;
   bool                 m_trail;
   
   int                  m_trigger_points;
   int                  m_trigger_left_depth;
   int                  m_trigger_right_depth;
   
   int                  m_level_points;
   int                  m_atr_period;
   double               m_atr_multiplier;
   int                  m_pivot_left_depth;
   int                  m_pivot_right_depth;
   
   int                  m_atr_handle;

public:
   //+------------------------------------------------------------------+
   //| Constructor - Initialize from inputs                             |
   //+------------------------------------------------------------------+
   CTrailing()
   {
      m_timeframe           = InpTimeframe;
      m_trigger_method      = InpTriggerMethod;
      m_level_method        = InpLevelMethod;
      m_trigger_points      = InpTriggerPoints;
      m_trigger_left_depth  = InpTrailTriggerLeftDepth;
      m_trigger_right_depth = InpTrailTriggerRightDepth;
      m_level_points        = InpLevelPoints;
      m_atr_period          = InpAtrPeriod;
      m_atr_multiplier      = InpAtrMultiplier;
      m_pivot_left_depth    = InpTrailPivotLeftDepth;
      m_pivot_right_depth   = InpTrailPivotRightDepth;
      
      m_atr_handle          = INVALID_HANDLE;
      m_trail               = false;
      
      // Initialize ATR if needed
      if(m_level_method == LEVEL_ATR_STOP)
      {
         m_atr_handle = iATR(_Symbol, m_timeframe, m_atr_period);
         if(m_atr_handle == INVALID_HANDLE)
            Print("ERROR: Failed to create ATR indicator");
      }
   }
   
   ~CTrailing()
   {
      if(m_atr_handle != INVALID_HANDLE)
         IndicatorRelease(m_atr_handle);
   }
  
   //+------------------------------------------------------------------+
   //| Main method: Should we trail this position?                      |
   //+------------------------------------------------------------------+
   bool ShouldTrail(ulong ticket)
   {
      if(!PositionSelectByTicket(ticket))
         return false;
      
      switch(m_trigger_method)
      {
         case TRIGGER_FIX_TRAIL:
            return TriggerFixTrail();
            
         case TRIGGER_PIVOT:
            return TriggerPivot();
            
         default:
            return false;
      }
   }
   
   //+------------------------------------------------------------------+
   //| Main method: Calculate new stop level                            |
   //+------------------------------------------------------------------+
   double CalculateStopLevel(ulong ticket)
   {
      if(!PositionSelectByTicket(ticket))
         return 0.0;
      
      switch(m_level_method)
      {
         case LEVEL_FIX_STOP:
            return LevelFixStop();
            
         case LEVEL_ATR_STOP:
            return LevelAtrStop();
            
         case LEVEL_PIVOT_STOP:
            return LevelPivotStop();
            
         default:
            return 0.0;
      }
   }
   
   //+------------------------------------------------------------------+
   //| TRIGGER METHODS                                                  |
   //+------------------------------------------------------------------+
   
private:
   bool TriggerFixTrail()
   {
      string symbol        = PositionGetString(POSITION_SYMBOL);
      double point         = SymbolInfoDouble(symbol, SYMBOL_POINT);
      double open_price    = PositionGetDouble(POSITION_PRICE_OPEN);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double profit_points;
      
      if(type == POSITION_TYPE_BUY)
      {
         double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
         profit_points = (bid - open_price) / point;
      }
      else if(type == POSITION_TYPE_SELL)
      {
         double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
         profit_points = (open_price - ask) / point;
      }
      else
         return false;
      
      return (profit_points >= m_trigger_points);
   }
   
   bool TriggerPivot()
   {
      string symbol        = PositionGetString(POSITION_SYMBOL);
      double open_price    = PositionGetDouble(POSITION_PRICE_OPEN);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      long  positionTime = PositionGetInteger(POSITION_TIME);
      
      // Find the pivot level (swing high/low) near entry
      return FindTriggerPivot(symbol, type, open_price,positionTime) > 0;
      
   }
   
   //+------------------------------------------------------------------+
   //| Helper: Find trigger pivot (swing high/low for breakout)         |
   //+------------------------------------------------------------------+
   double FindTriggerPivot(string symbol, ENUM_POSITION_TYPE type, double entry_price,long positionTime)
   {
      int barShift = iBarShift(symbol,m_timeframe,positionTime);
      if( barShift < m_trigger_right_depth ) return 0.0;
      
      int total_bars = barShift + m_trigger_left_depth + m_trigger_right_depth + 1;
      
      double high[], low[];
      ArraySetAsSeries(high, true);
      ArraySetAsSeries(low, true);
      
      if(CopyHigh(symbol, m_timeframe, 0, total_bars, high) <= 0)
         return 0.0;
      
      if(CopyLow(symbol, m_timeframe, 0, total_bars, low) <= 0)
         return 0.0;
      
      if(type == POSITION_TYPE_SELL)
      {
         // Find the most recent swing high BEFORE entry
         for(int i = m_trigger_right_depth; i < barShift; i++)
         {
            bool is_swing_high = true;
            
            for(int j = 1; j <= m_trigger_left_depth; j++)
            {
               if(i - j < 0) {is_swing_high = false; break;}
               if(high[i] <= high[i - j]) is_swing_high = false;
            }
            
            for(int j = 1; j <= m_trigger_right_depth; j++)
               if(high[i] <= high[i + j]) is_swing_high = false;
            
            if(is_swing_high && high[i] > entry_price)
               return high[i];
         }
      }
      else if(type == POSITION_TYPE_BUY)
      {
         // Find the most recent swing low BEFORE entry
         for(int i = m_trigger_right_depth; i < barShift; i++)
         {
            bool is_swing_low = true;
            
            for(int j = 1; j <= m_trigger_left_depth; j++)
               if(low[i] >= low[i - j]) is_swing_low = false;
            
            for(int j = 1; j <= m_trigger_right_depth; j++)
               if(low[i] >= low[i + j]) is_swing_low = false;
            
            if(is_swing_low && low[i] < entry_price)
               return low[i];
         }
      }
      
      return 0.0;
   }
   
   //+------------------------------------------------------------------+
   //| LEVEL METHODS                                                    |
   //+------------------------------------------------------------------+
   
   double LevelFixStop()
   {
      string symbol        = PositionGetString(POSITION_SYMBOL);
      double point         = SymbolInfoDouble(symbol, SYMBOL_POINT);
      double current_sl    = PositionGetDouble(POSITION_SL);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double desired_sl    = 0.0;
      
      if(type == POSITION_TYPE_BUY)
      {
         double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
         desired_sl = bid - m_level_points * point;
         
         if(current_sl > 0 && desired_sl <= current_sl)
            return 0.0;
      }
      else if(type == POSITION_TYPE_SELL)
      {
         double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
         desired_sl = ask + m_level_points * point;
         
         if(current_sl > 0 && desired_sl >= current_sl)
            return 0.0;
      }
      
      return NormalizePrice(symbol, desired_sl);
   }
   
   double LevelAtrStop()
   {
      if(m_atr_handle == INVALID_HANDLE)
         return 0.0;
      
      double atr[];
      ArraySetAsSeries(atr, true);
      
      if(CopyBuffer(m_atr_handle, 0, 0, 1, atr) <= 0)
         return 0.0;
      
      string symbol        = PositionGetString(POSITION_SYMBOL);
      double current_sl    = PositionGetDouble(POSITION_SL);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double atr_distance  = atr[0] * m_atr_multiplier;
      double desired_sl    = 0.0;
      
      if(type == POSITION_TYPE_BUY)
      {
         double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
         desired_sl = bid - atr_distance;
         
         if(current_sl > 0 && desired_sl >= current_sl)
            return 0.0;
      }
      else if(type == POSITION_TYPE_SELL)
      {
         double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
         desired_sl = ask + atr_distance;
         
         if(current_sl > 0 && desired_sl <= current_sl)
            return 0.0;
      }
      
      return NormalizePrice(symbol, desired_sl);
   }
   
   double LevelPivotStop()
   {
      string symbol        = PositionGetString(POSITION_SYMBOL);
      double current_sl    = PositionGetDouble(POSITION_SL);
      ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      
      // Calculate pivot using left/right depth
      double pivot_level = CalculateLevelPivot(symbol, type);
      
      if(pivot_level == 0.0)
         return 0.0;
      
      if(type == POSITION_TYPE_BUY)
      {
         // Use swing low as SL
         if(current_sl > 0 && pivot_level <= current_sl)
            return 0.0;
         
         if(pivot_level > current_sl || current_sl == 0)
            return NormalizePrice(symbol, pivot_level);
      }
      else if(type == POSITION_TYPE_SELL)
      {
         // Use swing high as SL
         if(current_sl > 0 && pivot_level >= current_sl)
            return 0.0;
         
         if(pivot_level < current_sl || current_sl == 0)
            return NormalizePrice(symbol, pivot_level);
      }
      
      return 0.0;
   }
   
   //+------------------------------------------------------------------+
   //| Helper: Calculate pivot point for LEVEL (swing high/low)         |
   //+------------------------------------------------------------------+
   double CalculateLevelPivot(string symbol, ENUM_POSITION_TYPE type)
   {
      int total_bars = m_pivot_left_depth + m_pivot_right_depth + 1;
      
      double high[], low[];
      ArraySetAsSeries(high, true);
      ArraySetAsSeries(low, true);
      
      if(CopyHigh(symbol, m_timeframe, 0, total_bars + 10, high) <= 0)
         return 0.0;
      
      if(CopyLow(symbol, m_timeframe, 0, total_bars + 10, low) <= 0)
         return 0.0;
      
      if(type == POSITION_TYPE_BUY)
      {
         // Find swing low
         for(int i = m_pivot_right_depth; i < ArraySize(low) - m_pivot_left_depth; i++)
         {
            bool is_swing_low = true;
            
            for(int j = 1; j <= m_pivot_left_depth; j++)
               if(low[i] >= low[i - j]) is_swing_low = false;
            
            for(int j = 1; j <= m_pivot_right_depth; j++)
               if(low[i] >= low[i + j]) is_swing_low = false;
            
            if(is_swing_low)
               return low[i];
         }
      }
      else if(type == POSITION_TYPE_SELL)
      {
         // Find swing high
         for(int i = m_pivot_right_depth; i < ArraySize(high) - m_pivot_left_depth; i++)
         {
            bool is_swing_high = true;
            
            for(int j = 1; j <= m_pivot_left_depth; j++)
            {
               if(i - j < 0) {is_swing_high = false; break;}
               if(high[i] <= high[i - j]) is_swing_high = false;
            }
            
            for(int j = 1; j <= m_pivot_right_depth; j++)
               if(high[i] <= high[i + j]) is_swing_high = false;
            
            if(is_swing_high)
               return high[i];
         }
      }
      
      return 0.0;
   }
   
   //+------------------------------------------------------------------+
   //| Helper: Normalize price to tick size                             |
   //+------------------------------------------------------------------+
   double NormalizePrice(string symbol, double price)
   {
      if(price <= 0.0)
         return 0.0;
      
      double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      return MathRound(price / tick_size) * tick_size;
   }
};
