public class MonthlyBonusProcessor {
    
    public class InputWrapper {
        @InvocableVariable(required=true)
        public Date startDate;
        
        @InvocableVariable(required=true)
        public Date endDate;
    }
    
    @InvocableMethod(label='Run Monthly Bonus Calculation')
    public static void runBonusCalculation(List<InputWrapper> inputs) {
        
        try {
            if (inputs == null || inputs.isEmpty()) {
                System.debug('MonthlyBonus: No inputs');
                return;
            }
            
            Date startDate = inputs[0].startDate;
            Date endDate   = inputs[0].endDate;
            
            List<Opportunity> opps = [
                SELECT Id, Sales_Agent__c, Total_Unit_Price__c, Reservation_Date__c, StageName
                FROM Opportunity
                WHERE (StageName = 'Reserved' OR StageName = 'Sold')
                AND Reservation_Date__c >= :startDate
                AND Reservation_Date__c <= :endDate
                AND Sales_Agent__c != NULL
                ORDER BY Sales_Agent__c, Reservation_Date__c ASC
            ]; 
            System.debug('opps.size()===>'+opps.Size());
            
            if (opps.isEmpty()) {
                System.debug('MonthlyBonus: No opportunities found');
                return;
            }
            
            // ================= USERS =================
            Set<Id> userIds = new Set<Id>();
            for (Opportunity opp : opps) {
                userIds.add(opp.Sales_Agent__c);
            }
            
            Map<Id, User> userMap = new Map<Id, User>(
                [SELECT Id, Profile.Name FROM User WHERE Id IN :userIds]
            );
            
            // ================= BONUS STRUCTURES =================
            List<Commission_Structure__c> bonusStructures = [
                SELECT Id, Target__c, Bonus_Amount__c
                FROM Commission_Structure__c
                WHERE Target__c != NULL
                ORDER BY Target__c ASC
            ];
            
            if (bonusStructures.isEmpty()) {
                System.debug('MonthlyBonus: No bonus structures');
                return;
            }
            
            // ================= CALCULATION =================
            Map<Id, Decimal> runningTotal = new Map<Id, Decimal>();
            Map<Id, Decimal> maxThreshold = new Map<Id, Decimal>();
            Map<Id, Opportunity> lastOpp = new Map<Id, Opportunity>();
            
            for (Opportunity opp : opps) {
                
                User u = userMap.get(opp.Sales_Agent__c);
                
                if (u == null || u.Profile.Name != 'Sales Agent') {
                    continue;
                }
                
                Decimal prev = runningTotal.containsKey(opp.Sales_Agent__c) 
                    ? runningTotal.get(opp.Sales_Agent__c) 
                    : 0;
                
                Decimal current = prev + (opp.Total_Unit_Price__c == null ? 0 : opp.Total_Unit_Price__c);
                
                Decimal highest = 0;
                
                for (Commission_Structure__c cs : bonusStructures) {
                    if (current >= cs.Target__c) {
                        highest = cs.Target__c;
                    }
                }
                
                runningTotal.put(opp.Sales_Agent__c, current);
                maxThreshold.put(opp.Sales_Agent__c, highest);
                lastOpp.put(opp.Sales_Agent__c, opp);
            }
            
            // ================= CREATE RECORD =================
            List<Sales_Commission__c> newRecords = new List<Sales_Commission__c>();
            
            for (Id agentId : maxThreshold.keySet()) {
                
                Decimal achieved = maxThreshold.get(agentId);
                if (achieved == 0) continue;
                
                Decimal totalBonus = 0;
                Id lastStructureId;
                Boolean isManualBonus = false;
                
                for (Commission_Structure__c cs : bonusStructures) {
                    
                    if (cs.Target__c <= achieved) {
                        
                        if (cs.Bonus_Amount__c == null) {
                            isManualBonus = true;
                            lastStructureId = cs.Id;
                        } else {
                            totalBonus += cs.Bonus_Amount__c;
                            lastStructureId = cs.Id;
                        }
                    }
                }
                
                Opportunity opp = lastOpp.get(agentId);
                if (opp == null) continue;
                
                if (totalBonus > 0 || isManualBonus) {
                    
                    List<Sales_Commission__c> existing = [
                        SELECT Id FROM Sales_Commission__c 
                        WHERE Opportunity__c = :opp.Id 
                        AND Commission_Type__c = 'Bonus'
                        LIMIT 1
                    ];
                    
                    if (!existing.isEmpty()) continue;
                    Decimal achievedAmount = runningTotal.get(agentId);
                    newRecords.add(new Sales_Commission__c(
                        Opportunity__c = opp.Id,
                        Commission_Structure__c = lastStructureId,
                        Commission_Type__c = 'Bonus',
                        Bonus_Amount__c = isManualBonus ? null : totalBonus,
                        Total_Current_Month_Agent_Sales_Amount__c = achievedAmount,
                        Status__c = 'Pending',
                        Role__c = 'Agent'
                    ));
                }
            }
            
            if (!newRecords.isEmpty()) {
                insert newRecords;
                System.debug('MonthlyBonus: Records Inserted = ' + newRecords.size());
            } else {
                System.debug('MonthlyBonus: No records created');
            }
            
        } catch (Exception e) {
            System.debug('MonthlyBonus ERROR: ' + e.getMessage());
        }
    }
}