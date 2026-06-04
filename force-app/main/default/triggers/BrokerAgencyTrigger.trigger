trigger BrokerAgencyTrigger on Broker__c (before insert) {
    
    for (Broker__c agency : Trigger.new) {
        
        if (agency.Approver__c == null) {
            try {
                agency.Approver__c = roundRobinBrokerAgencyHelper.getNextApprover();
            } catch (Exception e) {
                agency.addError('Failed to assign approver: ' + e.getMessage());
            }
        }
    }

}