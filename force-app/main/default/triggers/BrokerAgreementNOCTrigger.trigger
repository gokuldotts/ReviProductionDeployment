trigger BrokerAgreementNOCTrigger on Broker_Agreement_NOC__c (
    after insert,
    after update,
    after delete,
    after undelete
) {
    new BrokerAgreementNOCTriggerHandler().run();
}