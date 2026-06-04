@isTest
public class BrokerAgencyTriggerTest {

    @testSetup
    static void setup() {

        Profile crmAdminProfile = [
            SELECT Id
            FROM Profile
            WHERE Name='CRM Admin'
            LIMIT 1
        ];

        User u = new User(
            FirstName='Test',
            LastName='User',
            Email='test@test.com',
            Username='test'+System.currentTimeMillis()+'@test.com',
            Alias='tst1',
            CommunityNickname='tst1',
            TimeZoneSidKey='America/Los_Angeles',
            LocaleSidKey='en_US',
            EmailEncodingKey='UTF-8',
            ProfileId=crmAdminProfile.Id,
            LanguageLocaleKey='en_US',
            IsActive=true
        );

        insert u;
    }

    private static void createRoundRobinData(){

        User u = [
            SELECT Id,FirstName,LastName
            FROM User
            WHERE Email='test@test.com'
            LIMIT 1
        ];

        insert new Round_Robin_User__c(
            Name=u.FirstName+' '+u.LastName,
            User__c=u.Id,
            Object_Name__c='Broker Agency',
            IsActive__c=true
        );

        DynamicApprovers__c counter =
            DynamicApprovers__c.getInstance(
                'BrokerAgency'
            );

        if(counter == null){

            insert new DynamicApprovers__c(
                Name='BrokerAgency',
                Last_Index__c=0
            );
        }
    }

    @isTest
    static void testApproverAssigned(){

        createRoundRobinData();

        Test.startTest();

        Broker__c broker = new Broker__c(
            Name='Broker Test'
        );

        insert broker;

        Test.stopTest();

        Broker__c insertedBroker = [

            SELECT Id,Approver__c
            FROM Broker__c
            WHERE Id=:broker.Id
        ];

        System.assertNotEquals(
            null,
            insertedBroker.Approver__c
        );
    }


    @isTest
    static void testNoRRUsers(){

        Test.startTest();

        Database.SaveResult sr =
            Database.insert(
                new Broker__c(
                    Name='No RR'
                ),
                false
            );

        Test.stopTest();

        System.assertEquals(
            false,
            sr.isSuccess()
        );
    }
}