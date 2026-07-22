import { LightningElement, api, wire } from 'lwc';
import checkIsFrozenUnuit from '@salesforce/apex/AddPropertyControllerClone.checkIsFrozenUnuit';
import { updateRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import USER_ID from '@salesforce/user/Id';
import { getRecord } from 'lightning/uiRecordApi';

const FIELDS = ['User.Name'];

export default class FrozenUnitApprovalHandler extends LightningElement {
    @api recordId;
    inApproval = false;
    isApprovalButtonDisabled = false;
    userName;

    connectedCallback() {
        checkIsFrozenUnuit({ opportunityId: this.recordId })
            .then(result => {
                this.inApproval = result;
            })
            .catch(error => {
                console.error(error);
            });

    }
    @wire(getRecord, {
        recordId: USER_ID,
        fields: FIELDS
    })
    wiredUser({ error, data }) {
        if (data) {
            this.userName = data.fields.Name.value;
        } else if (error) {
            console.error(error);
        }
    }
    handleSendForApproval() {
        this.isApprovalButtonDisabled = true;
        const fields = {
            Id: this.recordId,
            isFrozen__c: true,
            Comment__c: `A frozen unit approval request has been submitted by ${this.userName}.`
        };

        const recordInput = { fields };

        updateRecord(recordInput)
            .then(() => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'The record has been submitted for approval successfully.',
                        variant: 'success'
                    })
                );

                this.showFrozenApprovalScreen = false;
            })
            .catch(error => {
                console.error(error);
                this.isApprovalButtonDisabled = false;

                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Error',
                        message: error.body?.message || 'Failed to update record.',
                        variant: 'error'
                    })
                );
            });

    }
}