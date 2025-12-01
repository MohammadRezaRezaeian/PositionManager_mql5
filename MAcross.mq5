//+------------------------------------------------------------------+
//|                                                   Rezaeian       |
//|                                     Copyright 2024, AmerAndish :)|
//|                                          https://www.tradeyaar.ir|
//+------------------------------------------------------------------+
#property copyright "AmerAndish :)"
#property link      "https://www.tradeyaar.ir"
#property version   "1.00"

#include "./positionManager/PositionManager.mqh"
// Global variables
CPositionManager trade;

input group  "==== MAIN INPUTS ===="
input int FastMAPeriod = 10;     
input int SlowMAPeriod = 30;     
input double LotSize = 0.1;      
input double StopLoss = 200;     
input double TakeProfit = 400;


 
double FastMA[], SlowMA[];
int handleFast, handleSlow;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(123456);
   
   ArraySetAsSeries(FastMA,true);
   ArraySetAsSeries(SlowMA,true);
   int lowtf = iMA(_Symbol, PERIOD_M1, FastMAPeriod, 0, MODE_SMA, PRICE_CLOSE);
   handleFast = iMA(_Symbol, _Period, FastMAPeriod, 0, MODE_SMA, PRICE_CLOSE);
   handleSlow = iMA(_Symbol, _Period, SlowMAPeriod, 0, MODE_SMA, PRICE_CLOSE);

   Print("MA Cross EA initialized.");
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   trade.OnTick();
   
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol,tick)) return;
   double _Bid = tick.bid;
   double _Ask = tick.ask;
   

   // Check buy signal
   if(buySignal())
   {
      if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
         trade.PositionClose(_Symbol);

      if(!PositionSelect(_Symbol))
         trade.Buy(LotSize,_Symbol,_Bid,_Bid-StopLoss*_Point,_Bid+TakeProfit*_Point);
   }

   // Check sell signal
   if(sellSignal())
   {
      if(PositionSelect(_Symbol) && PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
         trade.PositionClose(_Symbol);

      if(!PositionSelect(_Symbol))
         trade.Sell(LotSize,_Symbol,_Ask,_Ask+StopLoss*_Point,_Ask-TakeProfit*_Point);
   }
}
//+------------------------------------------------------------------+




//+------------------------------------------------------------------+
//| Check if a bullish MA cross occurred                              |
//+------------------------------------------------------------------+
bool buySignal()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol,tick)) return false;

   double _Bid = tick.bid;

   CopyBuffer(handleFast, 0, 0, 3, FastMA);
   CopyBuffer(handleSlow, 0, 0, 3, SlowMA);

   if(ArraySize(FastMA) < 2 || ArraySize(SlowMA) < 2)
      return false;

   return (FastMA[1] < SlowMA[1] && FastMA[0] > SlowMA[0]);
}

//+------------------------------------------------------------------+
//| Check if a bearish MA cross occurred                              |
//+------------------------------------------------------------------+
bool sellSignal()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol,tick)) return false;

   double _Ask = tick.ask;

   CopyBuffer(handleFast, 0, 0, 3, FastMA);
   CopyBuffer(handleSlow, 0, 0, 3, SlowMA);

   if(ArraySize(FastMA) < 2 || ArraySize(SlowMA) < 2)
      return false;

   return (FastMA[1] > SlowMA[1] && FastMA[0] < SlowMA[0]);
}
