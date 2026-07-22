import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import cloneOpportunityAndCloseOld from '@salesforce/apex/OpportunityCloneController.cloneOpportunityAndCloseOld';
import { CloseActionScreenEvent } from 'lightning/actions';
import { NavigationMixin } from 'lightning/navigation';

export default class CloneOpportunity extends NavigationMixin(LightningElement) {
    @api recordId;
    @track isLoading = false;

    handleConfirm() {
        this.isLoading = true;
        cloneOpportunityAndCloseOld({ opportunityId: this.recordId })
            .then((newOppId) => {
                this.isLoading = false;
                this.showToast('Success', 'Opportunity cloned successfully!', 'success');
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: newOppId,
                        actionName: 'view'
                    }
                });
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch((error) => {
                this.isLoading = false;
                this.showToast('Error', error.body?.message || 'Something went wrong', 'error');
            });
    }

    handleCancel() {
        try {
            this.dispatchEvent(new CloseActionScreenEvent());
        } catch(e) {}
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.recordId,
                actionName: 'view'
            }
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}