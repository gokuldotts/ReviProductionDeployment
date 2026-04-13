@IsTest
public class AccountTriggerHelperTest {
    @IsTest
    static void testCreateDocuments() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;
        
        Account acc1 = new Account(Name = 'Test Account');
        insert acc1;
        
        acc1.Name = 'Test Account2';
        update acc1;
        
        delete acc1;

        List<Account> accList = new List<Account>{ acc };
            
        Test.startTest();
        AccountTriggerHelper.createDocuments(accList);
        Test.stopTest();

    }
}