@isTest
public class APILoggerTest {

    @isTest
    static void testSuccessLog() {

        // Create fake HTTP response
        HttpResponse res = new HttpResponse();
        res.setStatusCode(200);
        res.setBody('{"message":"success"}');

        Test.startTest();

        APILogger.logCallout(
            '{"request":"test"}',
            res,
            null,
            'TestClass',
            'testSuccessLog'
        );

        APILogger.insertLogs();

        Test.stopTest();

        List<API_Log__c> logs = [
            SELECT Status__c, Response_Code__c, Response_Data__c
            FROM API_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('Success', logs[0].Status__c);
        System.assertEquals('200', logs[0].Response_Code__c);
    }

    @isTest
    static void testFailureLogFromResponse() {

        HttpResponse res = new HttpResponse();
        res.setStatusCode(400);
        res.setBody('Bad Request');

        Test.startTest();

        APILogger.logCallout(
            '{"request":"bad"}',
            res,
            null,
            'TestClass',
            'testFailureLogFromResponse'
        );

        APILogger.insertLogs();

        Test.stopTest();

        List<API_Log__c> logs = [
            SELECT Status__c, Failure_Reason__c
            FROM API_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('Failure', logs[0].Status__c);
        System.assert(logs[0].Failure_Reason__c.contains('HTTP Error'));
    }

    @isTest
    static void testExceptionLog() {

        Exception ex;
        try {
            Integer x = 1 / 0;
        } catch (Exception e) {
            ex = e;
        }

        Test.startTest();

        APILogger.logCallout(
            null,
            null,
            ex,
            'TestClass',
            'testExceptionLog'
        );

        APILogger.insertLogs();

        Test.stopTest();

        List<API_Log__c> logs = [
            SELECT Status__c, Failure_Reason__c
            FROM API_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('Failure', logs[0].Status__c);
        System.assertNotEquals(null, logs[0].Failure_Reason__c);
    }

    @isTest
    static void testNoLogsInsertedWhenEmpty() {

        Test.startTest();
        APILogger.insertLogs(); // Should not fail
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM API_Log__c]
        );
    }
}