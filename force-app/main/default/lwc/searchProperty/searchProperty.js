import { LightningElement, track, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import { getRecord } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';

const FIELDS = ['User.Profile.Name'];

export default class SearchProperty extends LightningElement {
    @track fullRecords = [];
    @track paginatedRecords = [];
    @track selectedRowIds = [];
    @api recordId;
    isFromSearch = true;

    currentPage = 1;
    pageSize = 50;
    totalPages = 0;
    totalRecords = 0;
    startRecord = 0;
    endRecord = 0;
    slectedRecord = [];
    errorMessage = false;
    profileName;
    disabledUnitStatus = false;

    get isData() {
        return this.fullRecords.length > 0;
    }

    @wire(getRecord, { recordId: USER_ID, fields: FIELDS })
    wiredUser({ error, data }) {
        if (data) {
            this.profileName = data.fields.Profile.value.fields.Name.value;

            if (
                this.profileName === 'System Administrator' ||
                this.profileName === 'Chairman' ||
                this.profileName === 'Board Member' ||
                this.profileName === 'CRM Admin'
            ) {
                this.disabledUnitStatus = false;
            } else {
                this.disabledUnitStatus = true;
            }
        } else if (error) {
            console.error(error);
        }
    }

    columns = [
        {
            label: 'Unit Number',
            fieldName: 'unitUrl',
            type: 'url',
            initialWidth: 120,
            typeAttributes: {
                label: { fieldName: 'Name' },
                target: '_blank'
            }
        },
        { label: 'Unit Plan', fieldName: 'Unit_Plan__c', type: 'url' },
        { label: 'Floor', fieldName: 'Floor__c', initialWidth: 80 },
        { label: 'Direction', fieldName: 'View__c', initialWidth: 100 },
        { label: 'Type', fieldName: 'Unit_Type__c', initialWidth: 80 },
        { label: 'View', fieldName: 'Direction__c', initialWidth: 340 },
        { label: 'Total(SQ.M)', fieldName: 'Total_Area_SQ_M__c', initialWidth: 120 },
        { label: 'Total(SQ.FT)', fieldName: 'Total_Area_SQ_FT__c', initialWidth: 120 },

        {
            label: 'Selling Price',
            fieldName: 'formattedSellingPrice',
            initialWidth: 120
        },

        { label: 'Unit Status', fieldName: 'Unit_Status__c', initialWidth: 120 }
    ];

    handleRecordFetch(event) {
        const originalData = event.detail;

        this.fullRecords = originalData.map(item => {
            let emoji = '';

            switch (item.Unit_Status__c) {
                case 'Available': emoji = '🟢'; break;
                case 'Reserved': emoji = '🟠'; break;
                case 'Booked': emoji = '🟡'; break;
                case 'Sold': emoji = '🔴'; break;
                case 'Deal Completed': emoji = '🔵'; break;
                default: emoji = '⚪';
            }

            return {
                ...item,
                formattedSellingPrice: item.Selling_Price__c
                    ? Number(item.Selling_Price__c).toLocaleString('en-US', {
                        minimumFractionDigits: 2,
                        maximumFractionDigits: 2
                    })
                    : '0.00',
                Unit_Status__c: `${emoji} ${item.Unit_Status__c}`
            };
        });

        this.errorMessage = this.fullRecords.length === 0;

        this.totalRecords = this.fullRecords.length;
        this.totalPages = Math.ceil(this.totalRecords / this.pageSize);
        this.currentPage = 1;

        this.updatePagination();
    }

    handleRowSelection(event) {
        this.selectedRowIds = event.detail.selectedRows.map(row => row.Id);
        this.slectedRecord = event.detail.selectedRows;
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