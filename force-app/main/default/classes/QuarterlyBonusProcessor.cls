/*public class QuarterlyBonusProcessor {
    
    public class InputWrapper {
        @InvocableVariable(required=true)
        public Date startDate;
        
        @InvocableVariable(required=true)
        public Date endDate;
    }
    
    @InvocableMethod(label='Run Quarterly Bonus Calculation')
    public static void runQuarterlyBonus(List<InputWrapper> inputs) {
        
        try {
            if (inputs == null || inputs.isEmpty()) {
                System.debug('QuarterlyBonus: No inputs');
                return;
            }
            
            Date startDate = inputs[0].startDate;
            Date endDate   = inputs[0].endDate;
            
            // ================= OPPORTUNITIES =================
            List<Opportunity> opps = [
                SELECT Id, Sale_Type__c, Total_Unit_Price__c, Reservation_Date__c
                FROM Opportunity
                WHERE StageName IN ('Reserved','Deal Closed')
                AND Reservation_Date__c >= :startDate
                AND Reservation_Date__c <= :endDate
                AND Reservation_Remaining_Amount__c = 0
                ORDER BY Reservation_Date__c ASC
            ];
            
            if (opps.isEmpty()) {
                System.debug('QuarterlyBonus: No opportunities found');
                return;
            }
            
            Integer directCount = 0;
            Integer indirectCount = 0;
            Decimal totalDirectAmount = 0;
            Opportunity lastOpp;
            
            for (Opportunity opp : opps) {
                
                lastOpp = opp;
                
                if (opp.Sale_Type__c == 'Direct') {
                    directCount++;
                    totalDirectAmount += (opp.Total_Unit_Price__c == null ? 0 : opp.Total_Unit_Price__c);
                    system.debug('oppId===>'+opp.Id);
                    system.debug('totalDirectAmount=====>'+totalDirectAmount);

                } 
                else if (opp.Sale_Type__c == 'Indirect') {
                    indirectCount++;
                }
            }
            
            // ================= CONDITION =================
            if (directCount < indirectCount) {
                System.debug('QuarterlyBonus: Condition failed (Direct < Indirect)');
                return;
            }
            
            // ================= COMMISSION STRUCTURE =================
            List<Commission_Structure__c> csList = [
                SELECT Id, Commission__c
                FROM Commission_Structure__c
                WHERE Name = 'Quarterly Additional Head Of Sales Commission'
                LIMIT 1
            ];
            
            if (csList.isEmpty() || csList[0].Commission__c == null) {
                System.debug('QuarterlyBonus: Commission structure missing');
                return;
            }
            
            Commission_Structure__c cs = csList[0];
            
            Decimal totalBonus = totalDirectAmount * cs.Commission__c;
            system.debug('totalBonus=====>'+totalBonus);
            
            if (lastOpp == null) {
                System.debug('QuarterlyBonus: No last opportunity');
                return;
            }
            
            // ================= DUPLICATE CHECK =================
            List<Sales_Commission__c> existing = [
                SELECT Id FROM Sales_Commission__c
                WHERE Opportunity__c = :lastOpp.Id
                AND Commission_Structure__c = :cs.Id
                LIMIT 1
            ];
            
            if (!existing.isEmpty()) {
                System.debug('QuarterlyBonus: Record already exists');
                return;
            }
            
            // ================= CREATE RECORD =================
            Sales_Commission__c sc = new Sales_Commission__c(
                Opportunity__c = lastOpp.Id,
                Commission_Structure__c = cs.Id,
                Commission_Type__c = 'Bonus',
                Bonus_Amount__c = totalBonus,
                Role__c = 'Head of Sales',
                Status__c = 'Pending'
            );
            
            insert sc;
            
            System.debug('QuarterlyBonus: Record created successfully');
            
        } catch (Exception e) {
            System.debug('QuarterlyBonus ERROR: ' + e.getMessage());
        }
    }
}*/

public class QuarterlyBonusProcessor {
    
    public class InputWrapper {
        @InvocableVariable(required=true)
        public Date startDate;
        
        @InvocableVariable(required=true)
        public Date endDate;
    }
    
    @InvocableMethod(label='Run Quarterly Bonus Calculation')
    public static void runQuarterlyBonus(List<InputWrapper> inputs) {
        
        try {
            if (inputs == null || inputs.isEmpty()) return;
            
            Date startDate = inputs[0].startDate;
            Date endDate   = inputs[0].endDate;
            
            // ================= OPPORTUNITIES =================
            List<Opportunity> opps = [
                SELECT Id, Sale_Type__c, Total_Unit_Price__c, Reservation_Date__c,
                       Additional_Head_Of_Sales_Commission__c
                FROM Opportunity
                WHERE StageName IN ('Reserved','Sold') // ️ KEEP API VALUE
                AND Reservation_Date__c >= :startDate
                AND Reservation_Date__c <= :endDate
                ORDER BY Reservation_Date__c ASC
            ];
            
            if (opps.isEmpty()) return;
            
            Integer directCount = 0;
            Integer indirectCount = 0;
            
            for (Opportunity opp : opps) {
                if (opp.Sale_Type__c == 'Direct') {
                    directCount++;
                } else if (opp.Sale_Type__c == 'Broker') {
                    indirectCount++;
                }
            }
            
            // ================= CONDITION =================
            if (directCount < indirectCount) return;
            
            // ================= COMMISSION STRUCTURE =================
            Commission_Structure__c cs = [
                SELECT Id, Commission__c
                FROM Commission_Structure__c
                WHERE Name = 'Quarterly Additional Head Of Sales Commission'
                LIMIT 1
            ];
            
            if (cs == null || cs.Commission__c == null) return;
            
            // ================= EXISTING RECORD CHECK =================
            Map<String, Sales_Commission__c> existingMap = new Map<String, Sales_Commission__c>();
            
            for (Sales_Commission__c sc : [SELECT Id, Opportunity__c, Commission_Structure__c FROM Sales_Commission__c WHERE Commission_Structure__c = :cs.Id AND Opportunity__c IN :opps ]) {
                existingMap.put(sc.Opportunity__c + '-' + sc.Commission_Structure__c, sc);
            }
            
            List<Sales_Commission__c> newComms = new List<Sales_Commission__c>();
            List<Opportunity> oppsToUpdate = new List<Opportunity>();
            
            for (Opportunity opp : opps) {
                
                if (opp.Sale_Type__c != 'Direct') continue;
                
                // Update Opportunity field (percentage)
                opp.Additional_Head_Of_Sales_Commission__c = cs.Commission__c;
                oppsToUpdate.add(opp);
                
                String key = opp.Id + '-' + cs.Id;
                
                //  Create Sales Commission Record
                if (!existingMap.containsKey(key)) {
                    
                    Sales_Commission__c sc = new Sales_Commission__c(
                        Opportunity__c = opp.Id,
                        Commission_Structure__c = cs.Id,
                        Commission_Type__c = 'Percentage',
                        Role__c = 'Head of Sales',
                        Status__c = 'Pending'
                    );
                    
                    newComms.add(sc);
                    existingMap.put(key, sc);
                }
            }
            System.debug('oppsToUpdate===>'+ oppsToUpdate);
            System.debug('oppsToUpdate count==>'+oppsToUpdate.size());
            if (!oppsToUpdate.isEmpty()) update oppsToUpdate;

            System.debug('newComms===>'+ newComms);
            System.debug('newComms count==>'+newComms.size());
            if (!newComms.isEmpty()) insert newComms;

            
        } catch (Exception e) {
            System.debug('QuarterlyBonus ERROR: ' + e.getMessage());
        }
    }
}