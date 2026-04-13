@isTest
public class BrokerTriggerHelperTest {
  @isTest
    Public static void testCreateDocuments() {
        Broker__c testBroker = new Broker__c(
            Name = 'Test Broker'
        );
        insert testBroker;
        testBroker.Name ='Test Update Broker';
        update testBroker;
        
        Broker__c testBroker2 = new Broker__c(
            Name = 'Test Broker'
        );
        insert testBroker2;
        delete testBroker2;

        
        Test.startTest();
        BrokerTriggerHelper.createDocuments(new List<Broker__c>{ testBroker });
        Test.stopTest();
        
        List<Document__c> createdDocs = [SELECT Id, Broker_Agency__c, Document_Name__c FROM Document__c WHERE Broker_Agency__c = :testBroker.Id];

        System.assertEquals(testBroker.Id, createdDocs[0].Broker_Agency__c, 'Broker ID should match.');
    }
}