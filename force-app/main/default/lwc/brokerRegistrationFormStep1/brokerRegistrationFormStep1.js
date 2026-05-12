import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import BROKER_OBJECT from '@salesforce/schema/Broker__c';
import PRIMARY_MOBILE_CODE_FIELD from '@salesforce/schema/Broker__c.Primary_Mobile_Code__c';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import { getPicklistValues } from 'lightning/uiObjectInfoApi';

export default class BrokerRegistrationFormStep1 extends LightningElement {
    @track record = {};
    // Picklist options for Primary_Mobile_Code__c
    @track primaryMobileCodeOptions = [];
    countryCode;

    @api brokerageType; // retained only if parent depends on it

    @wire(getObjectInfo, { objectApiName: BROKER_OBJECT })
    objectInfo;

    // Wire picklist for Primary_Mobile_Code__c
    @wire(getPicklistValues, {
        recordTypeId: '$objectInfo.data.defaultRecordTypeId',
        fieldApiName: PRIMARY_MOBILE_CODE_FIELD
    })
    wiredPrimaryMobileCodes({ data, error }) {
        if (data) {
            // Map options
            const opts = data.values?.map(v => ({ label: v.label, value: v.value })) || [];

            // Ensure UAE (+971) appears first after load
            // Try to find an option whose label includes +971 (covers different label variants)
            const uaeIndex = opts.findIndex(o => /\+971/.test(o.label));
            if (uaeIndex > -1) {
                const [uaeOpt] = opts.splice(uaeIndex, 1);
                this.primaryMobileCodeOptions = [uaeOpt, ...opts];
            } else {
                // If not found, prepend a sane default UAE option
                const uaeDefault = { label: 'UAE (+971)', value: '+971' };
                // Avoid duplicate if a value '+971' already exists with different label casing
                const existingValueIndex = opts.findIndex(o => o.value === '+971');
                if (existingValueIndex > -1) {
                    const [uaeExisting] = opts.splice(existingValueIndex, 1);
                    // Normalize label to 'UAE (+971)' while keeping value as is
                    const normalized = { label: 'UAE (+971)', value: uaeExisting.value };
                    this.primaryMobileCodeOptions = [normalized, ...opts];
                } else {
                    this.primaryMobileCodeOptions = [uaeDefault, ...opts];
                }
            }
        } else if (error) {
            // Non-blocking: show a toast and keep empty options
            this.showToast('Error', 'Unable to load Primary Mobile Code picklist', 'error');
            this.primaryMobileCodeOptions = [];
        }
    }



    connectedCallback() {
        // If brokerage type impacts phone validation, maintain UAE code knowledge only
        if (this.record?.Brokerage_Type__c === 'UAE Based Brokerage') {
            this.countryCode = '+971';
        }
    }

    // Simple helpers if brokerage type still used by parent
    get isUaeBrokerage() {
        return this.record?.Brokerage_Type__c === 'UAE Based Brokerage';
    }

    // Handlers
    handleBrokerageTypeChange(event) {
        const value = event.detail.value;
        this.record.Brokerage_Type__c = value;
        this.brokerageType = value;

        if (value === 'UAE Based Brokerage') {
            this.countryCode = '+971';
        } else {
            this.countryCode = '';
        }
        this.dispatchEvent(new CustomEvent('brokertypechange', { detail: { value } }));
    }

    //populate country code and non editable
    handlePhoneKeyDown(event) {
        const input = event.target;
        const cursorPosition = input.selectionStart;
        if (this.countryCode && cursorPosition <= this.countryCode.length) {
            if (event.key === 'Backspace' || event.key === 'Delete') {
                event.preventDefault();
                setTimeout(() => {
                    input.setSelectionRange(this.countryCode.length, this.countryCode.length);
                }, 0);
            }
        }
    }

    //place the cursor after country code for UAE based brkerage
    handlePhoneFocus(event) {
        if (this.countryCode && this.record.Preferred_Mobile_Number__c === this.countryCode) {
            setTimeout(() => {
                event.target.setSelectionRange(this.countryCode.length, this.countryCode.length);
            }, 0);
        }
    }


handleChange(event) {
    const fieldName = event.target.name;
    const fieldValue = event.target.value;

    // Map new field names and validations
    if (fieldName === 'License_Expiry_Date__c' ||
        fieldName === 'RERA_Registration_Expiry_Date__c' ||
        fieldName === 'Emirates_Id_Expiry_Date__c' ||
        fieldName === 'Passport_Expiry_Date__c') {
        this.validateDate(fieldName, fieldValue, event);
    } else if (fieldName === 'Email__c') {
        this.validateEmail(fieldName, fieldValue, event);
    } else if (fieldName === 'Primary_Mobile_Number__c') {
        // Only enforce prefix behavior if user tries to remove it in UAE case
        if (this.countryCode && !fieldValue.startsWith(this.countryCode)) {
            // Do not auto-insert defaults; just keep validation consistent
        }
        this.validatePhone(fieldName, fieldValue, event);
    } else {
        this.record[fieldName] = fieldValue;
    }
}

validateDate(fieldName, fieldValue, event) {
    console.log('Validating: ' + fieldName);

    // Normalize today’s date
    let todayDate = new Date();
    todayDate.setHours(0, 0, 0, 0);

    // Normalize selected date
    let selectedDate = new Date(fieldValue);
    selectedDate.setHours(0, 0, 0, 0);

    if (selectedDate < todayDate) {
        this.showToast('Error', 'Previous Date is not allowed', 'error');

        // Clear both record and UI field value
        this.record[fieldName] = '';
        event.target.value = '';
    } else {
        this.record[fieldName] = fieldValue;
    }
}

validateEmail(fieldName, fieldValue, event) {
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(fieldValue)) {
        event.target.setCustomValidity('Invalid email format');
    } else {
        event.target.setCustomValidity('');
        this.record[fieldName] = fieldValue;
    }
    event.target.reportValidity();
}
/*
validatePhone(fieldName, fieldValue, event) {
    
    const phoneRegex = /^[0-9+\-]+$/; // /^[+\-]?[0-9]{12}$/;/^\+?[0-9\-]{15}$/ ; 
   // const digitsOnly = fieldValue.replace(/\D/g, '');
    if (!phoneRegex.test(fieldValue)) {
        event.target.setCustomValidity('Invalid Phone Number');
    } else if(fieldValue.length!=12 ){
        console.log('Phone number cannot exceed 12 digits',+fieldValue.length);
        event.target.setCustomValidity('Phone number cannot exceed 12 digits');
    }
    else {
        event.target.setCustomValidity('');
        this.record[fieldName] = fieldValue; 
    }
    event.target.reportValidity();
}
*/

validatePhone(fieldName, fieldValue, event) {
    const BrokerageType = this.record.Brokerage_Type__c;
    const phoneRegex = /^[0-9+\-]+$/;

    if (!phoneRegex.test(fieldValue)) {
        event.target.setCustomValidity('Invalid Phone Number');
    } else if (BrokerageType === 'International Brokerage' && (fieldValue.length < 5 || fieldValue.length > 13)) {
        event.target.setCustomValidity('Invalid Phone Number, should be 5-13 digits');
    } else if (BrokerageType === 'UAE Based Brokerage' && (fieldValue.length !== 13)) {
        event.target.setCustomValidity('Invalid Phone Number, should be 13 digits');
    } else {
        event.target.setCustomValidity('');
        this.record[fieldName] = fieldValue;
    }
    event.target.reportValidity();
}



   /* @api validateField(){
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-combobox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);
        
        let returnVal;
        if(allValid){
            returnVal = 'True';
        } else {
            returnVal = 'Enter All Mandatory fields';
        }
        return returnVal;
    }*/
   
    @api validateField() {
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-combobox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);

        // UAE Phone number additional check
        if (this.record?.Brokerage_Type__c === 'UAE Based Brokerage') {
            // Ensure proper length rule already handled in validatePhone
        }

        return allValid ? 'True' : 'Enter All Mandatory fields';
    }


    @api getFinalData(){
       return this.record; 
    }

    showToast(title, message, variant){
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            mode: 'dismissable'
        });
        this.dispatchEvent(event);
    }

    // handle checkbox for Is_Active__c
    handleCheckbox(event) {
        const fieldName = event.target.name;
        const checked = event.target.checked;
        this.record[fieldName] = checked;
    }
}