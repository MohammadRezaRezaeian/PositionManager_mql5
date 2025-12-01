//+------------------------------------------------------------------+
//|                                            PositionManager.mqh   |
//+------------------------------------------------------------------+

input group  "======================== POSITION MANAGER =============================="

#include "TrailingStrategy.mqh"
#include <Trade\Trade.mqh>

//+------------------------------------------------------------------+
//| CPositionManager - Wrapper extending CTrade                      |
//+------------------------------------------------------------------+
class CPositionManager : public CTrade
{
private:
   CTrailing  *m_trailing;
   
public:
   CPositionManager()
   {
      m_trailing = new CTrailing();
   }
   
   ~CPositionManager()
   {
      if(CheckPointer(m_trailing) == POINTER_DYNAMIC)
         delete m_trailing;
   }
   
   //+------------------------------------------------------------------+
   //| Main trailing handler - call from OnTick()                       |
   //+------------------------------------------------------------------+
   void OnTick()
   {
      if(CheckPointer(m_trailing) == POINTER_INVALID)
         return;
      
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         // Get position ticket
         ulong ticket = PositionGetTicket(i);
         if(ticket <= 0)
            continue;
         
         // Select position to get properties
         if(!PositionSelectByTicket(ticket))
            continue;
         
         // 1) Check trigger condition
         if(!m_trailing.ShouldTrail(ticket))
            continue;
         
         // 2) Calculate new stop level
         double new_sl = m_trailing.CalculateStopLevel(ticket);
         
         if(new_sl <= 0.0)
            continue;
         
         // 3) Get current TP
         double current_tp = PositionGetDouble(POSITION_TP);
         
         // 4) Modify position using inherited CTrade method
         if(!PositionModify(ticket, new_sl, current_tp))
         {
            Print("Failed to modify position #", ticket, 
                  " Error: ", GetLastError());
         }
      }
   }
};
