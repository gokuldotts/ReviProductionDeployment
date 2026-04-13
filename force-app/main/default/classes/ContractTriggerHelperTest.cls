@isTest
public class ContractTriggerHelperTest {
    @testSetup
    static void setupData() {
        
        Profile stdProfile = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];
        
        User admin1 = new User(
            Alias = 'adm1',
            Email = 'adm1@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Admin1',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = stdProfile.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'adm1' + System.currentTimeMillis() + '@test.com'
        );
        insert admin1;
        
        Profile sysAdminProfile = [
            SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1
        ];
        
        User sysAdminUser = new User(
            Alias = 'sysadm',
            Email = 'sysadmin@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Admin',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = sysAdminProfile.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'sysadmin' + System.currentTimeMillis() + '@test.com'
        );
        insert sysAdminUser;
        
        PermissionSet ps = [
            SELECT Id 
            FROM PermissionSet 
            WHERE Name = 'Docomotion_Generator'
            LIMIT 1
        ];
        
        insert new PermissionSetAssignment(
            AssigneeId = sysAdminUser.Id,
            PermissionSetId = ps.Id
        );
    }
    
    @isTest
    static void testCreateDocuments() {
        
        User admin1 = [
            SELECT Id FROM User WHERE Alias = 'adm1' LIMIT 1
        ];
        
        User sysAdminUser = [
            SELECT Id FROM User WHERE Alias = 'sysadm' LIMIT 1
        ];
        
        insert new Contract_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = admin1.Id
        );
        
        Id businessRtId;
        Map<String, Schema.RecordTypeInfo> rtMap =
            Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName();
        if (rtMap.containsKey('Business_Account')) {
            businessRtId = rtMap.get('Business_Account').getRecordTypeId();
        }
        Account acc = new Account(Name = 'Test Account');
        if (businessRtId != null) {
            acc.RecordTypeId = businessRtId;
        }
        insert acc;
        
        Contract con = new Contract(
            //Name = 'Test Contract',
           AccountId = acc.id,
            StartDate  = Date.today(),        
            ContractTerm = 2,
            Status = 'Draft'
            
        );
        insert con;
        
        con.Name = 'Updated Contract';
        update con;
        
        Contract con2 = new Contract(
            //Name = 'Delete Contract',
            AccountId = acc.Id
        );
        insert con2;
        delete con2;
        
        System.runAs(sysAdminUser) {
            Test.startTest();
            ContractTriggerHelper.createDocuments(
                new List<Contract>{ con }
            );
            Test.stopTest();
        }
    }
}