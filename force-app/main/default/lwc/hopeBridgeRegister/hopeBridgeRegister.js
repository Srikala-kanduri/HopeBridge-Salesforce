
import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

import registerUser from '@salesforce/apex/HopeBridgeRegistrationController.registerUser';

import donorCard from '@salesforce/resourceUrl/HopeBridgeDonorCard';
import institutionCard from '@salesforce/resourceUrl/HopeBridgeInstitutionCard';

export default class HopeBridgeRegister extends NavigationMixin(LightningElement) {

    donorCardUrl = donorCard;
    institutionCardUrl = institutionCard;

    @track step = 'select';
    @track selectedRole = '';
    @track isLoading = false;
    @track errorMessage = '';
    @track acceptedTerms = false;
    @track showPassword = false;
    @track showConfirmPassword = false;

    @track formData = {
        fullName: '',
        email: '',
        mobile: '',
        password: '',
        confirmPassword: '',
        address: '',
        city: '',
        state: '',
        donorType: 'Individual',
        preferredCategory: '',
        institutionName: '',
        institutionType: '',
        registrationNumber: '',
        description: '',
        fileName: '',
        base64FileData: ''
    };

    donorTypes = [
        { label: 'Individual', value: 'Individual' },
        { label: 'Organization', value: 'Organization' }
    ];

    institutionTypes = [
        { label: 'Orphanage', value: 'Orphanage' },
        { label: 'NGO', value: 'NGO' },
        { label: 'Old Age Home', value: 'Old Age Home' },
        { label: 'Shelter Home', value: 'Shelter Home' },
        { label: 'Other', value: 'Other' }
    ];

    stateOptions = [
        { label: 'Andhra Pradesh', value: 'Andhra Pradesh' },
        { label: 'Telangana', value: 'Telangana' },
        { label: 'Karnataka', value: 'Karnataka' },
        { label: 'Kerala', value: 'kerala' },
        { label: 'Tamil Nadu', value: 'Tamil Nadu' },
        { label: 'Other', value: 'Other' }
    ];

    categoryOptions = [
        { label: 'Food', value: 'Food' },
        { label: 'Education', value: 'Education' },
        { label: 'Clothing', value: 'Clothing' },
        { label: 'Healthcare', value: 'Healthcare' },
        { label: 'Essentials', value: 'Essentials' },
        { label: 'Financial assistance', value: 'Financial assistance' }
    ];

    // Step getters

    get isSelectionStep() {
        return this.step === 'select';
    }

    get isFormStep() {
        return this.step === 'form';
    }

    get isSuccessStep() {
        return this.step === 'success';
    }

    get passwordInputType() {
        return this.showPassword ? 'text' : 'password';
    }

    get confirmPasswordInputType() {
        return this.showConfirmPassword ? 'text' : 'password';
    }

    get showPasswordIcon() {
        return this.showPassword ? 'utility:hide' : 'utility:preview';
    }

    get showConfirmPasswordIcon() {
        return this.showConfirmPassword ? 'utility:hide' : 'utility:preview';
    }

    get isDonor() {
        return this.selectedRole === 'Donor';
    }

    get isInstitution() {
        return this.selectedRole === 'Institution';
    }

    get formHeading() {
        return this.isDonor
            ? 'Register as Donor'
            : 'Register as Institution';
    }

    get formSubheading() {
        return this.isDonor
            ? 'Create your donor profile to support verified institutions.'
            : 'Submit your organization details for verification.';
    }

    // Role selection

    selectDonor() {
        this.selectedRole = 'Donor';
        this.step = 'form';
        this.errorMessage = '';
    }

    selectInstitution() {
        this.selectedRole = 'Institution';
        this.step = 'form';
        this.errorMessage = '';
    }

    goBack() {
        this.step = 'select';
        this.errorMessage = '';
    }

    handleLogin() {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Login'
            }
        });
    }

    // Input handling

    handleInput(event) {
        const fieldName = event.target.name;
        const fieldValue = event.detail?.value ?? event.target.value;

        this.formData = {
            ...this.formData,
            [fieldName]: fieldValue
        };

        // Revalidate password fields whenever either changes
        if (
            fieldName === 'password' ||
            fieldName === 'confirmPassword'
        ) {
            this.validatePasswords();
        }
    }

    handleTerms(event) {
        this.acceptedTerms = event.target.checked;
    }

    togglePasswordVisibility() {
        this.showPassword = !this.showPassword;
    }

    toggleConfirmPasswordVisibility() {
        this.showConfirmPassword = !this.showConfirmPassword;
    }

    // Password validation

    validatePasswords() {
        const passwordInput = this.template.querySelector(
            '[data-id="password"]'
        );

        const confirmInput = this.template.querySelector(
            '[data-id="confirmPassword"]'
        );

        if (!passwordInput || !confirmInput) {
            return false;
        }

        const password = this.formData.password;
        const confirmPassword = this.formData.confirmPassword;

        const passwordRegex = /^(?=.*[A-Za-z])(?=.*\d).{8,}$/;

        const passwordValid =
            passwordRegex.test(password);

        const confirmValid =
            confirmPassword.length > 0 &&
            password === confirmPassword;

        passwordInput.setCustomValidity(
            password && !passwordValid
                ? 'Password must contain at least 8 characters, including letters and numbers.'
                : ''
        );

        confirmInput.setCustomValidity(
            confirmPassword && !confirmValid
                ? 'Passwords do not match.'
                : ''
        );

        passwordInput.reportValidity();
        confirmInput.reportValidity();

        return passwordValid && confirmValid;
    }

    // Certificate upload

    handleFileUpload(event) {
        const file = event.target.files[0];

        if (!file) {
            return;
        }

        const allowedTypes = [
            'application/pdf',
            'image/jpeg',
            'image/png'
        ];

        if (!allowedTypes.includes(file.type)) {
            this.errorMessage =
                'Upload only a PDF, JPG or PNG certificate.';

            event.target.value = null;
            return;
        }

        if (file.size > 4 * 1024 * 1024) {
            this.errorMessage =
                'Certificate size must not exceed 4 MB.';

            event.target.value = null;
            return;
        }

        this.errorMessage = '';

        const reader = new FileReader();

        reader.onload = () => {
            this.formData = {
                ...this.formData,
                fileName: file.name,
                base64FileData: reader.result.split(',')[1]
            };
        };

        reader.onerror = () => {
            this.errorMessage =
                'Unable to read the certificate. Please try again.';
        };

        reader.readAsDataURL(file);
    }

    // Registration submission

    async handleSubmit() {
        this.errorMessage = '';

        const inputs = [
            ...this.template.querySelectorAll(
                'lightning-input, lightning-combobox, lightning-textarea'
            )
        ];

        const allValid = inputs.reduce((validSoFar, input) => {
            input.reportValidity();
            return input.checkValidity() && validSoFar;
        }, true);

        if (!allValid) {
            this.errorMessage =
                'Please complete all required fields correctly.';
            return;
        }

        // Validate passwords at field level
        if (!this.validatePasswords()) {
            return;
        }

        // Terms validation
        if (!this.acceptedTerms) {
            this.errorMessage =
                'Please accept the Terms and Conditions and Privacy Policy.';
            return;
        }

        // Institution name validation
        if (
            this.isInstitution &&
            !this.formData.institutionName.trim()
        ) {
            this.errorMessage = 'Institution Name is required.';
            return;
        }

        this.isLoading = true;

        try {
            const payload = {
                ...this.formData,
                role: this.selectedRole
            };

            const result = await registerUser({
                payloadJson: JSON.stringify(payload)
            });

            if (result === 'PENDING_APPROVAL') {
                this.step = 'success';
            } else if (result) {
                window.location.href = result;
            } else {
                this.errorMessage =
                    'Registration completed, but automatic login could not be started. Please sign in.';
            }

        } catch (error) {
            this.errorMessage =
                error.body?.message ||
                error.message ||
                'Registration failed. Please try again.';

        } finally {
            this.isLoading = false;
        }
    }
}
