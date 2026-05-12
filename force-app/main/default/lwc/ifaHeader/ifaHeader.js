import { LightningElement, track } from 'lwc';
import REVI_LOGO from '@salesforce/resourceUrl/Header_Logo_broker_Site';

export default class IfaHeader extends LightningElement {
    logoImage = REVI_LOGO;
    @track isMobileMenuOpen = false;
    @track isProjectsDropdownOpen = false;
    @track isScrolled = false;

    get mobileMenuClass() {
        return this.isMobileMenuOpen ? 'mobile-menu show' : 'mobile-menu';
    }

    get overlayClass() {
        return this.isMobileMenuOpen ? 'overlay show' : 'overlay';
    }

    get projectsDropdownClass() {
        return this.isProjectsDropdownOpen ? 'mobile-dropdown show' : 'mobile-dropdown';
    }

    get headerClass() {
        return this.isScrolled ? 'revi-header scrolled' : 'revi-header';
    }

    connectedCallback() {
        // Add scroll event listener when component is loaded
        window.addEventListener('scroll', this.handleScroll.bind(this));
    }

    disconnectedCallback() {
        // Remove scroll event listener when component is destroyed
        window.removeEventListener('scroll', this.handleScroll.bind(this));
    }

    handleScroll() {
        // Check if scrolled more than 50px
        if (window.scrollY > 50) {
            this.isScrolled = true;
        } else {
            this.isScrolled = false;
        }
    }

    toggleMenu() {
        this.isMobileMenuOpen = !this.isMobileMenuOpen;
        if (this.isMobileMenuOpen) {
            document.body.style.overflow = 'hidden';
        } else {
            document.body.style.overflow = '';
            this.isProjectsDropdownOpen = false;
        }
    }

    closeMenu() {
        this.isMobileMenuOpen = false;
        this.isProjectsDropdownOpen = false;
        document.body.style.overflow = '';
    }

    toggleProjectsDropdown(event) {
        event.preventDefault();
        this.isProjectsDropdownOpen = !this.isProjectsDropdownOpen;
    }
}