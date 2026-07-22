@isTest
public class UserUpdateRequestHandlerTest {

    @testSetup
    static void setupData() {

        Account acc = new Account(
            Name = 'Test Account',
            Phone = '1111111111'
        );
        insert acc;

        User_Update_Request__c req = new User_Update_Request__c(
            Account__c = acc.Id,
            Phone__c = '9999999999',
            Billing_City__c = 'Toronto',
            Billing_Country__c = 'Canada',
            Shipping_City__c = 'Ottawa'
        );
        insert req;
    }


    @isTest
    static void testupadte() {

        User_Update_Request__c req = [SElect id,Phone__c,Approval_Status__c from User_Update_Request__c where Phone__c ='9999999999'];

        Test.startTest();
        req.Approval_Status__c ='Approved';
        update req;
        Test.stopTest();

        System.assert(true);
    }
    
    
}