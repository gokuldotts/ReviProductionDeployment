/**
 * @description       Tests for FacebookLeadCaptureAPI REST resource.
 * Covers:
 *  - GET verification (200 for correct token, 403 for wrong)
 *  - POST webhook happy path: parses payload, fetches lead via mocked Graph API, creates Lead with mapped fields
 *  - POST negative path: non-200 Graph API response results in no Lead creation, still returns 200 to webhook
 *
 * Notes:
 *  - Uses HttpCalloutMock to isolate external callouts.
 *  - Assumes custom fields exist on Lead as referenced in the implementation.
 *  - Does not assert APILogger internals; ensures callout path executes.
 */
@IsTest
private class FacebookLeadCaptureAPITest {

    private class FacebookGraphSuccessMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            // Minimal realistic Graph API payload with field_data array
            // Includes: full_name, email, phone_number (with country code), company_name, apartment type
            String body = '{' +
                '"field_data": [' +
                    '{ "name": "full_name", "values": ["John Doe"] },' +
                    '{ "name": "email", "values": ["john.doe@example.com"] },' +
                    '{ "name": "phone_number", "values": ["+91 9876543210"] },' +
                    '{ "name": "company_name", "values": ["Acme Corp"] },' +
                    '{ "name": "what_type_of_apartment_are_you_looking_to_buy?", "values": ["2 BHK"] }' +
                ']' +
            '}';

            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(body);
            return res;
        }
    }

    private class FacebookGraphFailureMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('{"error":"internal"}');
            return res;
        }
    }

    @IsTest
    static void testGetVerificationSuccess() {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/FacebookLeadCapture/verify';
        req.httpMethod = 'GET';
        req.addParameter('hub.challenge', 'abc123');
        req.addParameter('hub.verify_token', 'MY_SECRET_TOKEN');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        FacebookLeadCaptureAPI.doGet();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode, 'Should return 200 for correct token');
        System.assertEquals('abc123', RestContext.response.responseBody.toString(), 'Should echo challenge');
    }

    @IsTest
    static void testGetVerificationForbidden() {
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/FacebookLeadCapture/verify';
        req.httpMethod = 'GET';
        req.addParameter('hub.challenge', 'abc123');
        req.addParameter('hub.verify_token', 'WRONG');

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        FacebookLeadCaptureAPI.doGet();
        Test.stopTest();

        System.assertEquals(403, RestContext.response.statusCode, 'Should return 403 for wrong token');
        System.assertEquals('Verification Failed', RestContext.response.responseBody.toString(), 'Should indicate failure');
    }

    @IsTest
    static void testPostWebhookCreatesLeadHappyPath() {
        // Mock Graph API call
        Test.setMock(HttpCalloutMock.class, new FacebookGraphSuccessMock());

        // Build webhook payload with one entry/change/value containing leadgen_id
        String leadgenId = '1234567890';
        String payload = '{' +
            '"entry": [' +
                '{ "changes": [' +
                    '{ "value": { "leadgen_id": "' + leadgenId + '" } }' +
                '] }' +
            ']' +
        '}';

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/FacebookLeadCapture';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(payload);

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        FacebookLeadCaptureAPI.doPost();
        Test.stopTest();

        // API should respond 200 Success to webhook
        System.assertEquals(200, RestContext.response.statusCode, 'POST should return 200');
        System.assertEquals('Success', RestContext.response.responseBody.toString(), 'Body should be Success');

        // Validate Lead created with mapped fields
        Lead created = [
            SELECT Id, FirstName, LastName, Email, Company, LeadSource, Description,
                   Facebook_Leadgen_ID__c, Original_Lead_Received_Date__c,
                   Primary_Mobile_Number__c, Primary_Mobile_Code__c, Phone, No_of_Bedroom__c
            FROM Lead
            WHERE Facebook_Leadgen_ID__c = :leadgenId
            LIMIT 1
        ];

        System.assertEquals('John', created.FirstName, 'FirstName from full_name');
        System.assertEquals('Doe', created.LastName, 'LastName from full_name');
        System.assertEquals('john.doe@example.com', created.Email, 'Email mapped');
        System.assertEquals('Acme Corp', created.Company, 'Company mapped');
        //System.assertEquals('Scalehub (Meta ads)', created.LeadSource, 'LeadSource fixed value');
        System.assert(created.Description != null && created.Description.contains(leadgenId), 'Description includes LeadgenID');
        System.assertEquals(leadgenId, created.Facebook_Leadgen_ID__c, 'Leadgen ID stored');
        System.assertEquals(Date.today(), created.Original_Lead_Received_Date__c, 'Received date set to today');
        // Phone parsing: "+91 9876543210" becomes code="+91", number="9876543210"
        System.assertEquals('+91', created.Primary_Mobile_Code__c, 'Country code parsed');
        System.assertEquals('9876543210', created.Primary_Mobile_Number__c, 'Primary number parsed');
        System.assertEquals('+91 9876543210', created.Phone, 'Phone retains original value when startsWith +');
        // Bedroom mapping from "2 BHK"
        System.assertEquals('2', created.No_of_Bedroom__c, 'Bedroom count parsed when contains 2');
    }

    @IsTest
    static void testPostWebhookNoLeadOnGraphFailure() {
        // Mock a failing Graph API response
        Test.setMock(HttpCalloutMock.class, new FacebookGraphFailureMock());

        String leadgenId = 'LEAD_FAIL_001';
        String payload = '{' +
            '"entry": [' +
                '{ "changes": [' +
                    '{ "value": { "leadgen_id": "' + leadgenId + '" } }' +
                '] }' +
            ']' +
        '}';

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestURI = '/services/apexrest/FacebookLeadCapture';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(payload);

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        FacebookLeadCaptureAPI.doPost();
        Test.stopTest();

        // Even on failure inside processing, handler returns 200 Success
        System.assertEquals(200, RestContext.response.statusCode, 'POST should still return 200 on internal failure');
        System.assertEquals('Success', RestContext.response.responseBody.toString(), 'Body should be Success');

        // Ensure no Lead was created with the failing leadgen id
        List<Lead> leads = [
            SELECT Id FROM Lead WHERE Facebook_Leadgen_ID__c = :leadgenId
        ];
        System.assertEquals(0, leads.size(), 'No lead should be created when Graph API fails');
    }
}