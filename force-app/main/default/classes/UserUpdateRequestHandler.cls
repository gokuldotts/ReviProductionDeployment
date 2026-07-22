public class UserUpdateRequestHandler {

    public static void updateAccounts(List<User_Update_Request__c> requestList) {

        Map<Id, Account> accMap = new Map<Id, Account>();

        // ✅ Field Mapping (custom → standard)
        Map<String, String> fieldMapping = new Map<String, String>{
            'Type__c' => 'Type',
            'Industry__c' => 'Industry',
            'Billing_City__c' => 'BillingCity',
            'Billing_Country__c' => 'BillingCountry',
            'Billing_State_Province__c' => 'BillingState',
            'Billing_Street__c' => 'BillingStreet',
            'Billing_Zip_Postal_Code__c' => 'BillingPostalCode',
            'Shipping_City__c' => 'ShippingCity',
            'Shipping_Country__c' => 'ShippingCountry',
            'Shipping_State_Province__c' => 'ShippingState',
            'Shipping_Street__c' => 'ShippingStreet',
            'Shipping_Zip_Postal_Code__c' => 'ShippingPostalCode',
            'Employees__c' => 'NumberOfEmployees',
            'Phone__c' => 'Phone',
            'First_Name__c' => 'FirstName',
            'Last_Name__c' => 'LastName',
            'Middle_Name__c' => 'MiddleName',
            'Name__c' => 'Name'
            // ⚠️ avoid Name mapping unless required
        };
        Set<String> skipFields = new Set<String>{
            'Id','Account__c','Approval_Status__c','Name',
            'CreatedDate','CreatedById','LastModifiedDate',
            'LastModifiedById','SystemModstamp','IsDeleted'
        };

        Map<String, Schema.SObjectField> accFields =
            Account.SObjectType.getDescribe().fields.getMap();

        for (User_Update_Request__c req : requestList) {

            if (req.Account__c == null) continue;

            Account acc = accMap.containsKey(req.Account__c)
                ? accMap.get(req.Account__c)
                : new Account(Id = req.Account__c);

            Map<String, Object> populatedFields = req.getPopulatedFieldsAsMap();

            for (String fieldName : populatedFields.keySet()) {

                if (skipFields.contains(fieldName)) continue;

                Object value = populatedFields.get(fieldName);
                if (value == null) continue;
                if (value instanceof String && String.isBlank((String)value)) continue;

                String targetField = fieldMapping.containsKey(fieldName)
                    ? fieldMapping.get(fieldName)
                    : fieldName;

                if (!accFields.containsKey(targetField)) continue;
                Schema.DescribeFieldResult dfr = accFields.get(targetField).getDescribe();
                Schema.DisplayType fieldType = dfr.getType();

                try {

                    if (fieldType == Schema.DisplayType.Integer) {
                        if (value instanceof Decimal) {
                            acc.put(targetField, ((Decimal)value).intValue());
                        } else if (value instanceof String) {
                            acc.put(targetField, Integer.valueOf((String)value));
                        } else {
                            acc.put(targetField, value);
                        }

                    } else if (fieldType == Schema.DisplayType.Double ||
                               fieldType == Schema.DisplayType.Currency ||
                               fieldType == Schema.DisplayType.Percent) {

                        if (value instanceof Integer) {
                            acc.put(targetField, Decimal.valueOf((Integer)value));
                        } else if (value instanceof String) {
                            acc.put(targetField, Decimal.valueOf((String)value));
                        } else {
                            acc.put(targetField, value);
                        }

                    } else if (fieldType == Schema.DisplayType.Boolean) {
                        if (value instanceof String) {
                            acc.put(targetField, Boolean.valueOf((String)value));
                        } else {
                            acc.put(targetField, value);
                        }

                    } else if (fieldType == Schema.DisplayType.Date && value instanceof Datetime) {
                        acc.put(targetField, ((Datetime)value).date());

                    } else {
                        acc.put(targetField, value);
                    }

                } catch (Exception e) {
                    System.debug('Skipped field: ' + fieldName + ' Reason: ' + e.getMessage());
                }
            }

            accMap.put(acc.Id, acc);
        }

        if (!accMap.isEmpty()) {
            update accMap.values();
        }
    }
}