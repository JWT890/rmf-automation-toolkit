#!/bin/bash

echo "Security Operations Plan (SOP) Generator"

# function gets the user input
# it prompts the user for input and returns the input
function get_user_input {
    read -p "$1: " user_input
    echo "$user_input"
}

# function get the date of the edit
function get_date {
    date +"%Y-%m-%d" >> SOP_Plan.txt
}

# function gets the owner of the SOP
# if no owner is specified, it defaults to the current user
function get_owner {
    owner=$(get_user_input "Enter the name of the SOP owner (default: $USER)")
    if [ -z "$owner" ]; then
        owner=$USER
    fi
    echo "SOP Owner: $owner" >> SOP_Plan.txt
}

# function gets who is editing the SOP
function the_editor {
    editor=$(get_user_input "Enter your preferred text editor (default: nano)")
    # deternines who
    editor=($whoami)
}

# function get the versino of the SOP
# if no version is specified, it defaults to 1.0
function get_version {
    version=$(get_user_input "Enter the version of the SOP (default: 1.0)")
    if [ -z "$version" ]; then
        version="1.0"
    fi
    echo "Version: $version" >> SOP_Plan.txt
}

# function creates the SOP Template
# it prompts the user for input and creates a template for the SOP
function create_sop_template {
    echo "Creating SOP template..."
    echo "--------------------------"

    # title
    echo -e "\n0. Title"
    echo "Enter the name of the documentation: $(get_user_input 'Enter the name of the documentation')"

    # introduction and purpose
    echo -e" \n1. Introduction"
    echo "Overview of the SOP and its purpose: $(get_user_input 'Enter the overview: ')" >> SOP_Plan.txt
    echo "Enter the purpose of the SOP: $(get_user_input 'Enter the purpose: ')" >> SOP_Plan.txt
    echo "Scope and Boundaries: $(get_user_input 'Enter the scope and boundaries: ')" >> SOP_Plan.txt

    # pre-requisites
    echo -e "\n2. Pre-requisites"
    echo "List of pre-requisites: $(get_user_input 'Enter the pre-requisites: ')" >> SOP_Plan.txt
    echo "Enter the tools and resources required: $(get_user_input 'Enter the tools and resources: ')" >> SOP_Plan.txt
    echo "Enter who has access to the resources: $(get_user_input 'Enter who has access: ')" >> SOP_Plan.txt

    # procedures
    echo -e "\n3. Procedures"
    echo "Enter the procedure steps: $(get_user_input 'Enter the procedure steps: ')" >> SOP_Plan.txt
    echo "Enter the roles and responsibilities: $(get_user_input 'Enter the roles and responsibilities: ')" >> SOP_Plan.txt
    echo "Enter the expected outcomes: $(get_user_input 'Enter the expected outcomes: ')" >> SOP_Plan.txt

    # validation and approval
    echo -e "\n4. Validation and Approval"
    echo "Enter the validation process: $(get_user_input 'Enter the validation process: ')" >> SOP_Plan.txt
    echo "Enter the approval process: $(get_user_input 'Enter the approval process: ')" >> SOP_Plan.txt
    echo "Enter the review frequency: $(get_user_input 'Enter the review frequency: ')" >> SOP_Plan.txt
    echo "Enter the approval authority: $(get_user_input 'Enter the approval authority: ')" >> SOP_Plan.txt
    echo "Enter the approval date: $(get_user_input 'Enter the approval date: ')" >> SOP_Plan.txt
    echo "Enter the next review date: $(get_user_input 'Enter the next review date: ')" >> SOP_Plan.txt
    echo "Enter the SOP status: $(get_user_input 'Enter the SOP status: ')" >> SOP_Plan.txt
    echo "Enter the SOP version: $(get_user_input 'Enter the SOP version: ')" >> SOP_Plan.txt
    echo "Enter the SOP owner: $(get_user_input 'Enter the SOP owner: ')" >> SOP_Plan.txt

    # verification
    echo -e "\n5. Verification"
    echo "Enter the verification process: $(get_user_input 'Enter the verification process: ')" >> SOP_Plan.txt
    echo "Enter the verification frequency: $(get_user_input 'Enter the verification frequency: ')" >> SOP_Plan.txt
    echo "Enter the verification authority: $(get_user_input 'Enter the verification authority: ')" >> SOP_Plan.txt
    echo "Enter the verification date: $(get_user_input 'Enter the verification date: ')" >> SOP_Plan.txt

    # change management
    echo -e "\n6. Change Management"
    echo "Enter the change management process: $(get_user_input 'Enter the change management process: ')" >> SOP_Plan.txt
    echo "Enter the change management frequency: $(get_user_input 'Enter the change management frequency: ')" >> SOP_Plan.txt
    echo "Enter the change management authority: $(get_user_input 'Enter the change management authority: ')" >> SOP_Plan.txt
    echo "Enter the change management date: $(get_user_input 'Enter the change management date: ')" >> SOP_Plan.txt
    echo "Enter the change management status: $(get_user_input 'Enter the change management status: ')" >> SOP_Plan.txt
    echo "Enter the change management version: $(get_user_input 'Enter the change management version: ')" >> SOP_Plan.txt
    echo "Enter the change management owner: $(get_user_input 'Enter the change management owner: ')" >> SOP_Plan.txt
    echo "Enter the change management notes: $(get_user_input 'Enter the change management notes: ')" >> SOP_Plan.txt
    echo "Enter the change management approval: $(get_user_input 'Enter the change management approval: ')" >> SOP_Plan.txt
    echo "Enter the change management review: $(get_user_input 'Enter the change management review: ')" >> SOP_Plan.txt
    echo "Enter the change management next review date: $(get_user_input 'Enter the change management next review date: ')" >> SOP_Plan.txt
    echo "Enter the change management status: $(get_user_input 'Enter the change management status: ')" >> SOP_Plan.txt
    echo "Enter the change management version: $(get_user_input 'Enter the change management version: ')" >> SOP_Plan.txt
    echo "Enter the change management owner: $(get_user_input 'Enter the change management owner: ')" >> SOP_Plan.txt
    echo "Enter the change management notes: $(get_user_input 'Enter the change management notes: ')" >> SOP_Plan.txt
    
    # revision history
    echo -e "\n7. Revision History"
    echo "Enter the revision history details: $(get_user_input 'Enter the revision history details: ')" >> SOP_Plan.txt
    echo "Enter the revision dates for logging and version control: $(get_user_input 'Enter the revision dates: ')" >> SOP_Plan.txt
    echo "Enter the revision notes: $(get_user_input 'Enter the revision notes: ')" >> SOP_Plan.txt

    # team members
    echo -e "\n8. Team Members"
    echo "Enter the team members involved the procedure: $(get_user_input 'Enter the team members: ')" >> SOP_Plan.txt
    echo "Enter the roles of the team members: $(get_user_input 'Enter the roles: ')" >> SOP_Plan.txt

    # references
    echo -e "\n9. References"
    echo "Enter the references used in the SOP: $(get_user_input 'Enter the references: ')" >> SOP_Plan.txt
    echo "Enter the related documents: $(get_user_input 'Enter the related documents: ')" >> SOP_Plan.txt
    echo "Enter the links to the documents: $(get_user_input 'Enter the links to the documents: ')" >> SOP_Plan.txt

    # appendices
    echo -e "\n10. Appendices"
    echo "Enter any appendices or additional information: $(get_user_input 'Enter the appendices: ')" >> SOP_Plan.txt
    echo "Enter any additional notes: $(get_user_input 'Enter the additional notes: ')" >> SOP_Plan.txt

    # handover
    echo -e "\n11. Handover"
    echo "Enter the handover process: $(get_user_input 'Enter the handover process: ')" >> SOP_Plan.txt
    echo "Enter the handover frequency: $(get_user_input 'Enter the handover frequency: ')" >> SOP_Plan.txt
    echo "Enter the handover authority: $(get_user_input 'Enter the handover authority: ')" >> SOP_Plan.txt
    echo "Enter the handover date: $(get_user_input 'Enter the handover date: ')" >> SOP_Plan.txt
    echo "Enter the handover status: $(get_user_input 'Enter the handover status: ')" >> SOP_Plan.txt
    echo "Enter the handover version: $(get_user_input 'Enter the handover version: ')" >> SOP_Plan.txt
    echo "Enter the handover owner: $(get_user_input 'Enter the handover owner: ')" >> SOP_Plan.txt
    echo "Enter the handover notes: $(get_user_input 'Enter the handover notes: ')" >> SOP_Plan.txt

    # defintions
    echo -e "\n12. Definitions"
    echo "Enter the definitions of terms used in the SOP: $(get_user_input 'Enter the definitions: ')" >> SOP_Plan.txt
    echo "Enter the acronyms used in the SOP: $(get_user_input 'Enter the acronyms: ')" >> SOP_Plan.txt
    echo "Enter the abbreviations used in the SOP: $(get_user_input 'Enter the abbreviations: ')" >> SOP_Plan.txt
    echo "Enter the glossary of terms used in the SOP: $(get_user_input 'Enter the glossary: ')" >> SOP_Plan.txt
    echo "Enter the definitions of any technical terms used in the SOP: $(get_user_input 'Enter the technical definitions: ')" >> SOP_Plan.txt

    # stakeholders
    echo -e "\n13. Stakeholders"
    echo "Enter the stakeholders involved in the SOP: $(get_user_input 'Enter the stakeholders: ')" >> SOP_Plan.txt
    echo "Enter the roles of the stakeholders: $(get_user_input 'Enter the roles of the stakeholders: ')" >> SOP_Plan.txt
    echo "Enter the responsibilities of the stakeholders: $(get_user_input 'Enter the responsibilities of the stakeholders: ')" >> SOP_Plan.txt
    echo "Enter the contact information of the stakeholders: $(get_user_input 'Enter the contact information: ')" >> SOP_Plan.txt
    # creates the SOP file
}

get_date
get_owner
the_editor
get_version
create_sop_template

echo "This SOP was generated and customized on $(date +"%Y-%m-%d") by $USER" >> SOP_Plan.txt

echo "SOP successfully created in SOP_Plan.txt"
echo "You can edit the SOP using your preferred text editor: $editor SOP_Plan.txt"
echo "Thank you for using the SOP Generator!"
exit 0