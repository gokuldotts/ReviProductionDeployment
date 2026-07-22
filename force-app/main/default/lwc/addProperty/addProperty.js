import { LightningElement, track, api } from 'lwc';
import assignUnitToOpportunity from '@salesforce/apex/AddPropertyControllerClone.assignUnitToOpportunity';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import modal from "@salesforce/resourceUrl/custommodalcss";
import { loadStyle } from "lightning/platformResourceLoader";

export default class AddProperty extends LightningElement {
    @track fullRecords = [];
    @track paginatedRecords = [];
    @track selectedUnitId;
    @track pdfUrl;
    @api recordId;
    unitStatus;
    errorMessage = false;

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
        { label: 'Unit Plan', fieldName: 'Unit_Plan__c', type: 'url' },
        { label: 'Floor', fieldName: 'Floor__c', initialWidth: 80 },
        { label: 'Direction', fieldName: 'View__c', initialWidth: 80 },
        { label: 'Type', fieldName: 'Unit_Type__c', initialWidth: 80 },
        { label: 'View', fieldName: 'Direction__c', initialWidth: 280 },
        { label: 'Total(SQ.M)', fieldName: 'Total_Area_SQ_M__c', initialWidth: 120 },
        { label: 'Total(SQ.FT)', fieldName: 'Total_Area_SQ_FT__c', initialWidth: 120 },

        {
            label: 'Selling Price',
            fieldName: 'formattedSellingPrice',
            initialWidth: 120
        }
    ];

    connectedCallback() {
        loadStyle(this, modal);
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
                    : '0.00'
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
        console.log('selectedRows', JSON.stringify(selectedRows));
        this.selectedUnitId = selectedRows.length > 0 ? selectedRows[0].Id : null;
        this.unitStatus = selectedRows.length > 0 ? selectedRows[0].Unit_Status__c : null;

        this.paginatedRecords = this.paginatedRecords.map(row => {
            return {
                ...row,
                isButtonDisabled: row.Id !== this.selectedUnitId
            };
        });
    }

    addUnit() {
        if (!this.selectedUnitId) {
            this.showToast('Error', 'Please select at least one record to add a unit.', 'error');
            return;
        }

        assignUnitToOpportunity({
            opportunityId: this.recordId,
            unitId: this.selectedUnitId,
            unitStatus: this.unitStatus
        })
            .then(result => {
                if (result == 'SUCCESS') {
                    this.showToast('Success', 'Unit assigned to Opportunity successfully.', 'success');
                    this.dispatchEvent(new CloseActionScreenEvent());
                    window.location.reload();
                } else {
                    this.showToast('Error', 'Some error occured. Please contact system admin.', 'error');
                }
            })
            .catch(error => {
                let message = error?.body?.message || 'Unknown error';
                this.showToast('Error', message, 'error');
            });
    }

    updatePagination() {
        const startIdx = (this.currentPage - 1) * this.pageSize;
        const endIdx = this.currentPage * this.pageSize;

        this.paginatedRecords = this.fullRecords.slice(startIdx, endIdx);

        this.paginatedRecords = this.paginatedRecords.map(row => {
            return {
                ...row,
                isButtonDisabled: true
            };
        });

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
    handleCancel() {
        this.dispatchEvent(new CloseActionScreenEvent());
        window.location.reload();
    }
}