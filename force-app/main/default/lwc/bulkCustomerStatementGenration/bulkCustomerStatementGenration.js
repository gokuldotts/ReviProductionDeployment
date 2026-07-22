import { LightningElement, track } from 'lwc';
import formFactor from '@salesforce/client/formFactor';
import getOpportunityRecords from '@salesforce/apex/CustomerStatementController.getOpportunityRecords';
import generateAndSavePDF from '@salesforce/apex/CustomerStatementController.generateAndSavePDF';
import deleteFile from '@salesforce/apex/CustomerStatementController.deleteFile';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

const IS_MOBILE = formFactor === 'Small';

// ── Desktop datatable columns ─────────────────────────────────
const COLUMNS = [
    {
        label: 'Opportunity Name',
        fieldName: 'opportunityLink',
        type: 'url',
        sortable: true,
        typeAttributes: { label: { fieldName: 'opportunityName' }, target: '_blank' },
        cellAttributes: { alignment: 'left' },
    },
    {
        label: 'Unit Number',
        fieldName: 'unitNumber',
        type: 'text',
        sortable: true,
    },
    {
        label: 'Account Name',
        fieldName: 'accountName',
        type: 'text',
        sortable: true,
    },
    {
        label: 'Deal Status',
        fieldName: 'DealStatus',
        type: 'text',
        sortable: true,
    },
    {
        label: 'Sales Agent',
        fieldName: 'salesAgent',
        type: 'text',
        sortable: true,
    },
    {
        label: 'Primary Email',
        fieldName: 'primaryEmail',
        type: 'email',
        sortable: true,
    }

];

// ── Desktop modal preview columns (no row actions needed in preview) ──
const PREVIEW_COLUMNS = [
    {
        label: 'Opportunity Name',
        fieldName: 'opportunityLink',
        type: 'url',
        typeAttributes: { label: { fieldName: 'opportunityName' }, target: '_blank' },
    },
    { label: 'Unit Number', fieldName: 'unitNumber', type: 'text' },
    { label: 'Account Name', fieldName: 'accountName', type: 'text' },
    { label: 'Deal Status', fieldName: 'DealStatus', type: 'text' },
    { label: 'Primary Email', fieldName: 'primaryEmail', type: 'email' },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Preview', name: 'preview' },
                { label: 'Download', name: 'download' },
            ],
        },
    },
];

// Status → CSS modifier map for badge colouring (mobile only)
const STATUS_CLASS_MAP = {
    'Closed Won': 'won',
    'Closed Lost': 'lost',
    'Negotiation': 'negotiation',
    'Proposal': 'proposal',
    'Prospecting': 'prospecting',
    'Qualification': 'qualification',
};

function statusModifier(status) {
    return STATUS_CLASS_MAP[status] || 'default';
}

export default class CustomerStatementGeneration extends LightningElement {

    @track opportunityList = [];
    @track paginatedData = [];
    @track selectedRows = [];
    @track showModal = false;
    @track isLoading = false;

    // Expose column definitions to template
    columns = COLUMNS;
    previewColumns = PREVIEW_COLUMNS;

    // Temporary SF file IDs to delete when component closes / modal closes
    pendingDeleteIds = [];

    searchKey = '';
    pageSize = IS_MOBILE ? 9 : 30;
    currentPage = 1;
    totalPages = 1;
    sortedBy = '';
    sortDirection = 'asc';

    // ─────────────────────────────────────────────────────────
    // PLATFORM FLAG  (exposed to template)
    // ─────────────────────────────────────────────────────────
    get isDesktop() { return !IS_MOBILE; }

    // ─────────────────────────────────────────────────────────
    // LIFECYCLE
    // ─────────────────────────────────────────────────────────
    connectedCallback() {
        this.loadData();
    }

    disconnectedCallback() {
        this.deletePendingFiles();
    }

    // ─────────────────────────────────────────────────────────
    // DATA
    // ─────────────────────────────────────────────────────────
    loadData() {
        getOpportunityRecords({ searchKey: this.searchKey })
            .then(result => {
                this.opportunityList = result;
                this.totalPages = Math.max(1, Math.ceil(result.length / this.pageSize));
                this.currentPage = 1;
                this.setPaginatedData();
            })
            .catch(error => {
                console.error('Error loading opportunities:', error);
                this.showToast('Error', 'Failed to load opportunities.', 'error');
            });
    }

    setPaginatedData() {
        const start = (this.currentPage - 1) * this.pageSize;
        const selectedIds = new Set(this.selectedRows.map(r => r.oppId));

        this.paginatedData = this.opportunityList
            .slice(start, start + this.pageSize)
            .map(row => {
                const isSelected = selectedIds.has(row.oppId);
                return {
                    ...row,
                    opportunityLink: '/' + row.oppId,
                    isSelected,
                    // Mobile card CSS classes
                    cardClass: 'csg-opp-card' + (isSelected ? ' csg-opp-card--selected' : ''),
                    checkboxClass: 'csg-checkbox' + (isSelected ? ' csg-checkbox--checked' : ''),
                    statusClass: 'csg-status-badge csg-status-badge--' + statusModifier(row.DealStatus),
                };
            });
    }

    // ─────────────────────────────────────────────────────────
    // SEARCH
    // ─────────────────────────────────────────────────────────
    handleSearch(event) {
        this.searchKey = event.target.value;
        this.loadData();
    }

    // ─────────────────────────────────────────────────────────
    // DESKTOP – datatable row selection
    // ─────────────────────────────────────────────────────────
    handleRowSelection(event) {
        const selected = event.detail.selectedRows;
        // Merge with selections from other pages
        const currentPageIds = new Set(this.paginatedData.map(r => r.oppId));

        // Keep rows selected on other pages, replace current page selections
        const otherPageSelections = this.selectedRows.filter(r => !currentPageIds.has(r.oppId));
        this.selectedRows = [...otherPageSelections, ...selected];
    }

    // IDs of currently-selected rows (drives selected-rows attr on datatable)
    get selectedRowIds() {
        return this.selectedRows.map(r => r.oppId);
    }

    // ─────────────────────────────────────────────────────────
    // DESKTOP – datatable row action (Preview / Download)
    // ─────────────────────────────────────────────────────────
    // handleRowAction(event) {
    //     const actionName = event.detail.action.name;
    //     const row        = event.detail.row;
    //     console.log('name===>'+actionName);
    //     console.log('event===>'+JSON.stringify(event));
    //     console.log('row.opportunityName===>'+row.opportunityName);

    //     if (actionName === 'preview') {
    //         window.open('/apex/CustomerStatement?id=' + row.oppId, '_blank');
    //     } else if (actionName === 'download') {
    //         const link    = document.createElement('a');
    //         link.href     = '/apex/CustomerStatement?id=' + row.oppId + '&download=true';
    //         link.target   = '_self';
    //         link.download = (row.opportunityName || 'CustomerStatement') + '.pdf';
    //         document.body.appendChild(link);
    //         link.click();
    //         document.body.removeChild(link);
    //     }
    // }
    handleRowAction(event) {
        const action = event.detail.action.name;
        const row = event.detail.row;

        if (action === 'preview') {
            window.open('/apex/CustomerStatement?id=' + row.oppId, '_blank');
        } else if (action === 'download') {
            this.triggerDesktopDownload(row.oppId, row.opportunityName);
        }
    }
    // triggerDesktopDownload(oppId, oppName) {
    //     const link = document.createElement('a');
    //     link.href = '/apex/CustomerStatement?id=' + oppId + '&download=true';
    //     link.target = '_self';
    //     link.download = oppName + '.pdf';
    //     document.body.appendChild(link);
    //     link.click();
    //     document.body.removeChild(link);
    // }
    triggerDesktopDownload(oppId, oppName) {
        const link = document.createElement('a');
        link.href = '/apex/CustomerStatement?id=' + oppId + '&download=true';
        link.target = '_blank';
        link.download = oppName + '.pdf';

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }
    handleDownloadAll() {
        this.isLoading = true;
        console.log('this.selectedRows.lenght==>', this.selectedRows.length)
        try {
            this.selectedRows.forEach((row, index) => {
                console.log('Processing', index, row.oppId);

                setTimeout(() => {
                    console.log('Downloading', row.oppId);
                    // this.triggerDesktopDownload(row.oppId, row.opportunityName);
                    if (this.isDesktop) {
                        this.triggerDesktopDownload(row.oppId, row.opportunityName);
                    } else {
                        this.mobileDownload(row.oppId, row.opportunityName);
                    }
                }, index * 2000);
            });
        } catch (error) {
            console.error(error);
        } finally {
            this.isLoading = false;
        }
    }
    /* async handleDownloadAll() {
         this.isLoading = true;
 
         try {
             for (const row of this.selectedRows) {
 
                 if (this.isDesktop) {
                     this.triggerDesktopDownload(
                         row.oppId,
                         row.opportunityName
                     );
 
                     await new Promise(resolve =>
                         setTimeout(resolve, 2000)
                     );
                 } else {
                     await this.mobileDownload(
                         row.oppId,
                         row.opportunityName
                     );
                 }
             }
         } catch (error) {
             console.error(error);
         } finally {
             this.isLoading = false;
         }
     }*/
    // ─────────────────────────────────────────────────────────
    // DESKTOP – datatable sort
    // ─────────────────────────────────────────────────────────
    handleSort(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy = fieldName;
        this.sortDirection = sortDirection;

        const multiplier = sortDirection === 'asc' ? 1 : -1;
        const sorted = [...this.opportunityList].sort((a, b) => {
            const aVal = (a[fieldName] || '').toString().toLowerCase();
            const bVal = (b[fieldName] || '').toString().toLowerCase();
            return aVal < bVal ? -1 * multiplier : aVal > bVal ? 1 * multiplier : 0;
        });

        this.opportunityList = sorted;
        this.currentPage = 1;
        this.setPaginatedData();
    }

    // ─────────────────────────────────────────────────────────
    // MOBILE – card selection
    // ─────────────────────────────────────────────────────────
    handleCardClick(event) {
        if (event.target.closest('.csg-opp-card__actions') ||
            event.target.closest('.csg-opp-card__check') ||
            event.target.tagName === 'A') return;
        this.toggleSelection(event.currentTarget.dataset.id);
    }

    handleCheckboxClick(event) {
        event.stopPropagation();
        this.toggleSelection(event.currentTarget.dataset.id);
    }

    toggleSelection(oppId) {
        const idx = this.selectedRows.findIndex(r => r.oppId === oppId);
        if (idx === -1) {
            const record = this.opportunityList.find(r => r.oppId === oppId);
            if (record) this.selectedRows = [...this.selectedRows, record];
        } else {
            this.selectedRows = this.selectedRows.filter(r => r.oppId !== oppId);
        }
        this.setPaginatedData();
    }

    handleLinkClick(event) {
        event.stopPropagation();
    }

    handleActionAreaClick(event) {
        event.stopPropagation();
    }

    // ─────────────────────────────────────────────────────────
    // DESKTOP ACTIONS  (direct VF page — nothing saved in SF)
    // ─────────────────────────────────────────────────────────
    handlePreviewClick(event) {
        event.stopPropagation();
        const oppId = event.currentTarget.dataset.id;
        window.open('/apex/CustomerStatement?id=' + oppId, '_blank');
    }

    // ─────────────────────────────────────────────────────────
    // MOBILE ACTION  (generate → download → queue delete)
    // ─────────────────────────────────────────────────────────
    handleMobileDownloadClick(event) {
        event.stopPropagation();
        const oppId = event.currentTarget.dataset.id;
        const name = event.currentTarget.dataset.name;
        this.mobileDownload(oppId, name);
    }

    async mobileDownload(oppId, oppName) {
        this.isLoading = true;
        let contentDocumentId = null;

        try {
            const result = await generateAndSavePDF({ opportunityId: oppId, oppName });

            contentDocumentId = result.contentDocumentId;

            if (!result.publicDownloadUrl) {
                throw new Error('Public download URL was not generated.');
            }

            const link = document.createElement('a');
            link.href = result.publicDownloadUrl;
            link.target = '_self';
            link.download = (oppName || 'CustomerStatement') + '.pdf';
            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);

            this.pendingDeleteIds.push(contentDocumentId);
            contentDocumentId = null;

            this.showToast('Success', 'Downloading Customer Statement…', 'success');

        } catch (error) {
            const msg = error?.body?.message || error?.message || 'Unknown error';
            this.showToast('Error', 'Failed to generate PDF: ' + msg, 'error');
        } finally {
            this.isLoading = false;
            if (contentDocumentId) this.pendingDeleteIds.push(contentDocumentId);
        }
    }

    // All PDF Download for mobile
    async allMobilePDFDownload(oppId, oppName) {
        let contentDocumentId = null;

        try {
            const result = await generateAndSavePDF({
                opportunityId: oppId,
                oppName
            });

            contentDocumentId = result.contentDocumentId;

            const link = document.createElement('a');
            link.href = result.publicDownloadUrl;
            link.target = '_self';
            link.download = (oppName || 'CustomerStatement') + '.pdf';

            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);

            this.pendingDeleteIds.push(contentDocumentId);

        } catch (error) {
            console.error(error);
        }
    }

    // ─────────────────────────────────────────────────────────
    // MODAL
    // ─────────────────────────────────────────────────────────
    openModal() {
        if (!this.hasSelection) {
            this.showToast('Warning', 'Please select at least one Opportunity.', 'warning');
            return;
        }
        this.showModal = true;
    }

    closeModal() {
        this.showModal = false;
        this.selectedRows = [];
        this.setPaginatedData();
        this.deletePendingFiles();
    }

    get hasSelection() { return this.selectedRows.length > 0; }
    get selectedCount() { return this.selectedRows.length; }
    get modalSubheader() {
        const c = this.selectedRows.length;
        return c + ' opportunit' + (c === 1 ? 'y' : 'ies') + ' selected';
    }

    // ─────────────────────────────────────────────────────────
    // PAGINATION
    // ─────────────────────────────────────────────────────────
    handleNext() { if (this.currentPage < this.totalPages) { this.currentPage++; this.setPaginatedData(); } }
    handlePrevious() { if (this.currentPage > 1) { this.currentPage--; this.setPaginatedData(); } }
    handleFirstPage() { this.currentPage = 1; this.setPaginatedData(); }
    handleLastPage() { this.currentPage = this.totalPages; this.setPaginatedData(); }

    get disablePrevious() { return this.currentPage === 1; }
    get disableNext() { return this.currentPage === this.totalPages; }
    get totalRecords() { return this.opportunityList.length; }
    get hasRecords() { return this.paginatedData.length > 0; }
    get startRecord() { return this.totalRecords === 0 ? 0 : ((this.currentPage - 1) * this.pageSize) + 1; }
    get endRecord() { const e = this.currentPage * this.pageSize; return e > this.totalRecords ? this.totalRecords : e; }

    // ─────────────────────────────────────────────────────────
    // HELPERS
    // ─────────────────────────────────────────────────────────
    deletePendingFiles() {
        if (!this.pendingDeleteIds.length) return;
        const ids = [...this.pendingDeleteIds];
        this.pendingDeleteIds = [];
        ids.forEach(id => {
            deleteFile({ contentDocumentId: id })
                .catch(err => console.warn('Could not delete temp PDF:', id, err));
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}