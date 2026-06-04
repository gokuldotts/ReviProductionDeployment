public class roundRobinBrokerAgencyHelper {
    public static Id getNextApprover() {
            
            List<Round_Robin_User__c> eligibleRoosters = [
                SELECT Id, User__c 
                FROM Round_Robin_User__c 
                WHERE Object_Name__c = 'Broker Agency' 
                  AND User__r.IsActive = true
                ORDER BY Name ASC
            ];
            
            
            // Extract User IDs from Rooster records
            List<Id> userIds = new List<Id>();
            for (Round_Robin_User__c rooster : eligibleRoosters) {
                if (rooster.User__c != null) {
                    userIds.add(rooster.User__c);
                }
            }
            
        
            // Step 2: Get current counter
            DynamicApprovers__c  counter = DynamicApprovers__c.getInstance('BrokerAgency');
            if (counter == null) {
                counter = new DynamicApprovers__c (
                    Name = 'BrokerAgency',
                    Last_Index__c = 0
                );
            }
            
            Integer currentIndex = (Integer)counter.Last_Index__c;
        
            // Ensure index is within bounds
            if (currentIndex >= userIds.size()) {
                currentIndex = 0;
            }
            
            // Step 3: Get the selected approver
            Id selectedApproverId = userIds[currentIndex];
            
        	integer num = userIds.size();
            // Step 4: Update counter for next round
            Integer nextIndex =  Math.mod((currentIndex + 1), num);
            counter.Last_Index__c = nextIndex;
            upsert counter;
            
            return selectedApproverId;
        }
}