import { LightningElement, track, api, wire } from 'lwc';
import assignUnitToOpportunity from '@salesforce/apex/AddPropertyController.assignUnitToOpportunity';
import getPaymentPlans from '@salesforce/apex/AddPropertyController.getPaymentPlans';
import getSelectedUnit from '@salesforce/apex/AddPropertyController.getSelectedUnit';
import getSalesOfferPDFUrl from '@salesforce/apex/AddPropertyController.getSalesOfferPDFUrl';
import sendEmailToCustomer from '@salesforce/apex/AddPropertyController.sendEmailToCustomer';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import modal from "@salesforce/resourceUrl/custommodalcss";
import { loadStyle } from "lightning/platformResourceLoader";
import { CurrentPageReference } from 'lightning/navigation';
import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';

const FIELDS = ['User.Profile.Name'];

export default class GenerateSalesOffer extends LightningElement {
    @track fullRecords = [];
    @track paginatedRecords = [];
    @track paymentPlanOptions = [];
    @track selectedUnitId;
    @track isModalOpen = false;
    @track showSalesOffer = false;
    @track selectedUnit = false;
    @track pdfUrl;
    @api recordId;
    @track paymentType;
    errorMessage = false;
    profileName;

    currentPage = 1;
    pageSize = 50;
    totalPages = 0;
    totalRecords = 0;
    startRecord = 0;
    endRecord = 0;

    get isData() {
        return this.fullRecords.length > 0;
    }

    columns = [
        {
            label: 'Unit Number',
            fieldName: 'unitUrl',
            type: 'url',
            initialWidth: 110,
            typeAttributes: {
                label: { fieldName: 'Name' },
                target: '_blank'
            }
        },
        { label: 'Floor', fieldName: 'Floor__c', initialWidth: 80 },
        { label: 'Direction', fieldName: 'View__c', initialWidth: 80 },
        { label: 'Type', fieldName: 'Unit_Type__c', initialWidth: 80 },
        { label: 'View', fieldName: 'Direction__c', initialWidth: 280 },
        { label: 'Total(SQ.M)', fieldName: 'Total_Area_SQ_M__c', initialWidth: 120 },
        { label: 'Total(SQ.FT)', fieldName: 'Total_Area_SQ_FT__c', initialWidth: 120 },
        {
            label: 'Selling Price',
            fieldName: 'formattedSellingPrice',
            type: 'text',
            initialWidth: 120
        },
        {
            label: 'Sales Offer',
            type: 'button',
            initialWidth: 120,
            typeAttributes: {
                label: 'Sales Offer',
                name: 'sales_offer',
                title: 'Create Sales Offer',
                variant: 'neutral',
                disabled: { fieldName: 'isButtonDisabled' }
            }
        }
    ];

    paymentTypeOptions = [
        { label: '--None--', value: 'None' },
        { label: 'Cash', value: 'Cash' },
        { label: 'Mortgage', value: 'Mortgage' }
    ];

    paymentPlanColumns = [
        { label: 'Plan Name', fieldName: 'Name', type: 'text' },
    ];

    @wire(getRecord, { recordId: USER_ID, fields: FIELDS })
    wiredUser({ error, data }) {
        if (data) {
            this.profileName = data.fields.Profile.value.fields.Name.value;
        } else if (error) {
            console.error(error);
        }
    }

    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            if (!this.recordId && currentPageReference.state.recordId) {
                this.recordId = currentPageReference.state.recordId;
            }
        }
    }

    connectedCallback() {
        loadStyle(this, modal);

        getSelectedUnit({ oppId: this.recordId })
            .then(result => {
                if (result.length > 0) {
                    this.selectedUnit = true;

                    const mappedResult = result.map(unit => {
                        return {
                            ...unit,
                            unitUrl: '/lightning/r/Unit__c/' + unit.Id + '/view'
                        };
                    });

                    this.handleRecordFetch({ detail: mappedResult });
                }
            })
            .catch(error => {
                console.error(error);
            });
    }

    handleRecordFetch(event) {
        this.fullRecords = event.detail.map(row => {
            return {
                ...row,
                formattedSellingPrice: row.Selling_Price__c
                    ? Number(row.Selling_Price__c).toLocaleString('en-US', {
                        minimumFractionDigits: 2,
                        maximumFractionDigits: 2
                    })
                    : '0.00',
                isButtonDisabled: true
            };
        });

        this.errorMessage = this.fullRecords.length === 0;

        this.totalRecords = this.fullRecords.length;
        this.totalPages = Math.ceil(this.totalRecords / this.pageSize);
        this.currentPage = 1;

        this.updatePagination();
    }

    handleRowSelection(event) {
        const selectedRows = event.detail.selectedRows;
        this.selectedUnitId = selectedRows.length > 0 ? selectedRows[0].Id : null;

        this.paginatedRecords = this.paginatedRecords.map(row => {
            return {
                ...row,
                isButtonDisabled: row.Id !== this.selectedUnitId
            };
        });
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        if (actionName === 'sales_offer' && this.selectedUnitId != null) {
            this.openPaymentPlanModal();
        }
    }

    handlePaymentTypeChange(event) {
        this.selectedPaymentPlan = '';
        this.paymentType = event.detail.value;

        getPaymentPlans({ unitId: this.selectedUnitId, paymentType: this.paymentType })
            .then(result => {
                this.paymentPlanOptions = result;
            })
            .catch(error => {
                console.error(error);
            });
    }

    openPaymentPlanModal() {
        this.isModalOpen = true;
    }

    closePaymentPlanModal() {
        this.isModalOpen = false;
    }

    handleNext() {
        if (!this.selectedPaymentPlan || this.selectedPaymentPlan.length === 0) {
            this.showToast('Error', 'Please select the Payment Plan.', 'error');
            return;
        }

        // const hasRestrictedPlan = this.selectedPaymentPlan.some(
        //     row => row.Name === '40-60 Payment Plan'
        // );

        // if (hasRestrictedPlan && this.profileName != 'Chairman') {
        //     this.showToast('Error', 'The 40-60 Payment Plan can only be selected by Head Management.', 'error');
        //     return;
        // }

        this.closePaymentPlanModal();
        this.showSalesOffer = true;

        const idsString = this.selectedPaymentPlan.map(plan => plan.Id).join(',');
        const unitId = this.selectedUnitId;

        getSalesOfferPDFUrl({ paymentPlanId: idsString, unitId: unitId })
            .then(result => {
                this.pdfUrl = result;
            })
            .catch(error => {
                console.error(error);
            });
    }

    closeSalesOfferModal() {
        this.showSalesOffer = false;
    }

    handlePaymentPlanSelection(event) {
        this.selectedPaymentPlan = event.detail.selectedRows;
    }

    sendOfferToCustomer() {
        const idsString = this.selectedPaymentPlan.map(plan => plan.Id).join(',');

        sendEmailToCustomer({
            paymentPlanId: idsString,
            opportunityId: this.recordId,
            unitId: this.selectedUnitId
        })
            .then(() => {
                this.showToast('Success', 'Sales Offer sent to the customer successfully.', 'success');
                this.dispatchEvent(new CloseActionScreenEvent());
            })
            .catch(error => {
                console.error(error);
            });
    }

    updatePagination() {
        const startIdx = (this.currentPage - 1) * this.pageSize;
        const endIdx = this.currentPage * this.pageSize;

        this.paginatedRecords = this.fullRecords.slice(startIdx, endIdx);

        this.startRecord = startIdx + 1;
        this.endRecord = Math.min(endIdx, this.totalRecords);
    }

    get isFirstPage() {
        return this.currentPage === 1;
    }

    get isLastPage() {
        return this.currentPage === this.totalPages;
    }

    goToFirst() {
        this.currentPage = 1;
        this.updatePagination();
    }

    goToPrevious() {
        if (this.currentPage > 1) {
            this.currentPage--;
            this.updatePagination();
        }
    }

    goToNext() {
        if (this.currentPage < this.totalPages) {
            this.currentPage++;
            this.updatePagination();
        }
    }

    goToLast() {
        this.currentPage = this.totalPages;
        this.updatePagination();
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant,
                mode: 'dismissable'
            })
        );
    }
}