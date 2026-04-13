import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import cloneOpportunityAndCloseOld from '@salesforce/apex/OpportunityCloneController.cloneOpportunityAndCloseOld';
import { CloseActionScreenEvent } from 'lightning/actions';
import LightningConfirm from 'lightning/confirm';
import { NavigationMixin } from 'lightning/navigation';

export default class CloneOpportunity extends NavigationMixin(LightningElement) {
    @api recordId;
    @track isLoading = false;


    async connectedCallback() {
        console.log('recordId-->', this.recordId);
        const result = await LightningConfirm.open({
            message: 'Are you sure want to create new Opportunity.',
            variant: 'header',
            label: 'Replace file',
            theme: 'warning',
        });
        if (result) {
            this.cloneOpportunity();
        }
        else {
            this.dispatchEvent(new CloseActionScreenEvent());
        }
    }

    cloneOpportunity() {
        cloneOpportunityAndCloseOld({ opportunityId: this.recordId })
            .then((newOppId) => {
                this.showToast('Success', 'Opportunity cloned successfully!', 'success');

                // Redirect to new Opportunity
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
                this.showToast('Error', error.body?.message || 'Something went wrong', 'error');
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}