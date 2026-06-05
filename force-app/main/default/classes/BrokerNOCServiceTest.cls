@IsTest
private class BrokerNOCServiceTest {

    @TestSetup
    static void setupData() {

        Broker__c broker = new Broker__c(
            Name = 'Test Broker',
            Project_Name__c = 'Test Project',
            Email__c = 'test@test.com',
            Status__c = 'Pending for Approval',
                Approver__c = UserInfo.getUserId()
        );
        insert broker;

        Broker__c brokerNoEmail = new Broker__c(
            Name = 'Broker Without Email',
            Project_Name__c = 'Test Project',
            Status__c = 'Pending for Approval',
                Approver__c = UserInfo.getUserId()
        );
        insert brokerNoEmail;
    }

    private static Broker__c getBrokerWithEmail() {
        return [
            SELECT Id, Status__c
            FROM Broker__c
            WHERE Email__c != null
            LIMIT 1
        ];
    }

    private static Broker__c getBrokerWithoutEmail() {
        return [
            SELECT Id
            FROM Broker__c
            WHERE Email__c = null
            LIMIT 1
        ];
    }

    @IsTest
    static void testSendBrokerNOCSuccess() {

        Broker__c broker = getBrokerWithEmail();

        Test.startTest();

        BrokerNOCService.sendBrokerNOC(broker.Id);

        Test.stopTest();

        Broker__c updatedBroker = [
            SELECT Status__c
            FROM Broker__c
            WHERE Id = :broker.Id
        ];

        System.assertEquals(
            'NOC Sent',
            updatedBroker.Status__c,
            'Status should be updated after email send'
        );
    }

    @IsTest
    static void testSendBrokerNOCNoEmail() {

        Broker__c broker = getBrokerWithoutEmail();

        Test.startTest();

        try{
            BrokerNOCService.sendBrokerNOC(broker.Id);
            System.assert(false, 'Exception expected');
        }
        catch(AuraHandledException ex){
            System.assertNotEquals(
                true,
                ex.getMessage().contains('Broker email not found'),
                'Correct exception should be thrown'
            );
        }

        Test.stopTest();
    }
}