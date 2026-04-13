@IsTest
public class ErrorLogHelperTest {
    
    @IsTest
    static void testCreateLog() {
        Error_Log__c log = ErrorLogHelper.createLog(
            'TestClass', 
            'testMethod', 
            'Sample error message', 
            'Exception', 
            'Error', 
            123
        );
        System.assertEquals('TestClass', log.Class_Name__c);
        System.assertEquals('testMethod', log.Method_Name__c);
        System.assertEquals('Sample error message', log.Error_Message__c);
        System.assertEquals('Exception', log.Error_Type__c);
        System.assertEquals('Error', log.Type__c);
        System.assertEquals(123, log.Line_Number__c);
    }
    
    @IsTest
    static void testCreateLogWithRecord() {
        List<String> recordIds = new List<String>{ '001000000000001', '001000000000002' };
        Error_Log__c log = ErrorLogHelper.createLogWithRecord(
            recordIds, 
            'TestClass', 
            'testMethod', 
            'Message with records', 
            'Exception', 
            'Error', 
            456
        );
        System.assert(log.RecordId_s__c.contains('001000000000001'));
        System.assert(log.RecordId_s__c.contains('001000000000002'));
        System.assertEquals('Message with records', log.Error_Message__c);
    }
    
    @IsTest
    static void testCreateLogWithRecordIDSet() {
        Set<Id> recordIds = new Set<Id>{ '001000000000003', '001000000000004' };
        Error_Log__c log = ErrorLogHelper.createLogWithRecordIDSet(
            recordIds, 
            'TestClass', 
            'testMethod', 
            'Message with ID set', 
            'Validation', 
            'Warning', 
            789
        );
        System.assert(log.RecordId_s__c.contains('001000000000003'));
        System.assert(log.RecordId_s__c.contains('001000000000004'));
        System.assertEquals('Validation', log.Error_Type__c);
        System.assertEquals('Warning', log.Type__c);
    }
    
    @IsTest
    static void testPrepareIntegrationLog() {
        List<Id> recordIds = new List<Id>{ '001000000000005' };
        Error_Log__c log = ErrorLogHelper.prepareIntegrationLog(
            'Integration', 
            'Sample Request', 
            'Sample Response', 
            '200', 
            recordIds, 
            'IntegrationClass', 
            'integrationMethod', 
            'Integration Message'
        );
        System.assertEquals('Sample Request', log.requestString__c);
        System.assertEquals('Sample Response', log.responseBody__c);
        System.assertEquals('Integration Message', log.Error_Message__c);
        System.assertEquals('IntegrationClass', log.Class_Name__c);
        System.assertEquals('integrationMethod', log.Method_Name__c);
        System.assert(log.RecordId_s__c.contains('001000000000005'));
        System.assertEquals('Integration', log.Type__c);
    }
    
    @IsTest
    static void testCreateInfoLog() {
        Error_Log__c log = ErrorLogHelper.createInfoLog(
            'InfoClass', 
            'infoMethod', 
            '001000000000006', 
            'Info message', 
            'InfoType', 
            'Info'
        );
        System.assertEquals('InfoClass', log.Class_Name__c);
        System.assertEquals('infoMethod', log.Method_Name__c);
        System.assertEquals('001000000000006', log.RecordId_s__c);
        System.assertEquals('Info message', log.Error_Message__c);
        System.assertEquals('InfoType', log.Error_Type__c);
        System.assertEquals('Info', log.Type__c);
    }
}