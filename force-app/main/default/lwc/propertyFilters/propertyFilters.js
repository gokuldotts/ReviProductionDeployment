import { LightningElement, wire, track, api } from 'lwc';
import loadAllFilterOptions from '@salesforce/apex/PropertyFiltersController.loadAllFilterOptions';
import getFilteredProducts from '@salesforce/apex/PropertyFiltersController.getFilteredProducts';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getUserProfileName from '@salesforce/apex/PropertyFiltersController.getUserProfileName';

export default class PropertyFilters extends LightningElement {

    @track propertyTypeOptions = [];
    @track projectOptions = [];
    @track buildingOptions = [];
    @track unitStatusOptions = [];
    @track floorOptions = [];
    @track viewOptions = [];
    @track directionOptions = [];
    @track unitTypesOptions = [];
    @track salesOption1Options = [];
    @track salesOption2Options = [];
    @track products = [];
    @track unitsName = [];
    @api isFromSearch;
    selectedProductIds = new Set();
    isProjectDisabled = false;
    isBuildingDisabled = false;
    projectId = '';
    selectedBuildingId = '';
    selectedUnitStatus = '';
    selectedFloor = '';
    selectedView = '';
    direction = '';
    selectedPropertyType = '';
    @api isunitstatusavailable;
    selectedOptions1 = '';
    selectedOptions2 = '';
    selectedUnitType = '';
    selectedUnitName = '';
    profileName;

    connectedCallback() {
        getUserProfileName()
            .then(result => {
                this.profileName = result;
                console.log('Profile Name:', result);
            })
            .catch(error => {
                console.error(error);
            });
    }

    @wire(loadAllFilterOptions)
    wiredFilterOptions({ data, error }) {
        if (data) {
            console.log('data - ', data);
            this.projectOptions = data.projects;
            this.buildingOptions = data.buildings;
            //this.unitStatusOptions = data.unitStatus;
            console.log('this.unitStatusOptions', data.unitStatus);
            if (this.isFromSearch && (this.profileName == 'System Administrator' || this.profileName == 'Chairman' || this.profileName == 'Board Member' || this.profileName == 'CRM Admin')) {
                this.unitStatusOptions = data.unitStatus;
            } else {
                this.unitStatusOptions = data.unitStatus.filter(
                    opt => opt.label === 'Available' || opt.value === 'Available' ||
                        opt.label === 'Frozen' || opt.value === 'Frozen'
                );
            }
            this.floorOptions = data.floors;
            this.viewOptions = data.views;
            this.directionOptions = data.directions;
            this.propertyTypeOptions = data.propertyTypes;
            this.unitNames = data.unitsName;
            this.unitTypesOptions = data.unitTypes;
            this.salesOption1Options = data.option1;
            this.salesOption2Options = data.option2;

            // 1. Default Unit Type = 'Residential'
            const residential = this.propertyTypeOptions.find(opt => opt.label === 'Residential Unit' || opt.value === 'Residential Unit');
            if (residential) {
                this.selectedPropertyType = residential.value;
            }

            // 1. Default Unit Status = 'Available'
            console.log('this.isunitstatusavailable - ', this.isunitstatusavailable);
            console.log('this.isunitstatusavailable - ', this.isunitstatusavailable);
            const availableOption = data.unitStatus.find(opt => opt.label === 'Available' || opt.value === 'Available' || opt.label === 'Frozen' || opt.value === 'Frozen');
            if (availableOption) {
                console.log('availableOption-->', availableOption);
                this.selectedUnitStatus = availableOption.value;
            }


            // 2. Auto-select + disable Project if only 1
            if (this.projectOptions && this.projectOptions.length <= 1) {
                this.projectId = this.projectOptions[0]?.value;
                this.isProjectDisabled = true; // create this tracked variable and bind to combobox
            }

            // 3. Auto-select + disable Building if only 1
            if (this.buildingOptions && this.buildingOptions.length <= 1) {
                this.selectedBuildingId = this.buildingOptions[0]?.value;
                this.isBuildingDisabled = true; // create this tracked variable too
            }
        } else if (error) {
            console.error('Error getting filter options', error);
        }
    }

    handleResetProperties() {
        this.selectedFloor = '';
        this.selectedView = '';
        this.direction = '';
        this.selectedOptions1 = '';
        this.selectedOptions2 = '';
        this.selectedUnitType = '';
        this.selectedUnitName = '';
    }



    onChangePropertyType(event) {
        this.selectedPropertyType = event.target.value;
        console.log('selectedPropertyType-->', this.selectedPropertyType);
    }

    handleSectionHeaderClick() {
        const sectionContainer = this.template.querySelector('[data-id="collapsibleSectionContainer"]');
        if (sectionContainer) {
            sectionContainer.classList.toggle('slds-is-open');
        }
    }

    closeSection() {
        const section = this.template.querySelector('[data-id="collapsibleSectionContainer"]');
        if (section) {
            section.classList.remove('slds-is-open');
            //  section.classList.add('slds-is-collapsed'); // optional – SLDS collapsed style
        }
    }
    handleUnitTypeChange(event) {
        this.selectedUnitType = event.detail.value;
    }
    handleOptions1Change(event) {
        this.selectedOptions1 = event.detail.value;
    }
    handleOptions2Change(event) {
        this.selectedOptions2 = event.detail.value;
    }
    handleUnitNameChange(event) {
        this.selectedUnitName = event.detail.value;
    }


    handleProjectChange(event) {
        this.projectId = event.detail.value;
    }

    handleBuildingChange(event) {
        this.selectedBuildingId = event.detail.value;
    }

    handleUnitStatusChange(event) {
        this.selectedUnitStatus = event.detail.value;
    }

    handleFloorChange(event) {
        this.selectedFloor = event.detail.value;
    }

    handleViewChange(event) {
        this.selectedView = event.detail.value;
    }

    handleDirectionChange(event) {
        this.direction = event.detail.value;
    }

    handleSearchProperties() {
        this.closeSection();
        getFilteredProducts({
            projectId: this.projectId,
            buildingId: this.selectedBuildingId,
            unitStatus: this.selectedUnitStatus,
            floor: this.selectedFloor,
            view: this.selectedView,
            direction: this.direction,
            selectedPropertyType: this.selectedPropertyType,
            selectedOptions1: this.selectedOptions1,
            selectedOptions2: this.selectedOptions2,
            selectedUnitType: this.selectedUnitType,
            selectedUnitName: this.selectedUnitName
        }).then(result => {
            console.log('result-->' + JSON.stringify(result));
            const fetchEvent = new CustomEvent('recordfetch', {
                detail: result.map(unit => {
                    return {
                        ...unit,
                        unitUrl: '/lightning/r/Unit__c/' + unit.Id + '/view'
                    };
                })
            });

            this.dispatchEvent(fetchEvent);
        }).catch(error => {
            console.error('Error fetching products', error);
        });
    }
}