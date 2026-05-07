--[[
en_US.lua - American English Locale

XiYuan Mailbox - Tidal Origins, Connecting Infinity

American English translations.
]]

return {
    --=========================================================================
    -- Application Info
    --=========================================================================
    app_name = "XiYuan Mailbox",
    app_version = "V3.4.0",
    app_description = "Tidal Origins, Connecting Infinity",
    app_copyright = "Copyright (c) 2024 XiYuan Mailbox Team",

    --=========================================================================
    -- Menu
    --=========================================================================
    menu = {
        file = "File",
        edit = "Edit",
        view = "View",
        compose = "Compose",
        folder = "Folders",
        tools = "Tools",
        help = "Help",
    },

    --=========================================================================
    -- Buttons
    --=========================================================================
    button = {
        ok = "OK",
        cancel = "Cancel",
        save = "Save",
        delete = "Delete",
        edit = "Edit",
        send = "Send",
        reply = "Reply",
        reply_all = "Reply All",
        forward = "Forward",
        compose = "Compose",
        close = "Close",
        refresh = "Refresh",
        search = "Search",
        settings = "Settings",
        add = "Add",
        remove = "Remove",
        move = "Move",
        copy = "Copy",
        select_all = "Select All",
        deselect_all = "Deselect All",
        mark_read = "Mark as Read",
        mark_unread = "Mark as Unread",
        archive = "Archive",
        junk = "Mark as Spam",
        not_junk = "Not Spam",
    },

    --=========================================================================
    -- Folders
    --=========================================================================
    folder = {
        inbox = "Inbox",
        sent = "Sent",
        drafts = "Drafts",
        trash = "Trash",
        spam = "Spam",
        archive = "Archive",
        outbox = "Outbox",
        starred = "Starred",
        important = "Important",
    },

    --=========================================================================
    -- Mail View
    --=========================================================================
    mail = {
        from = "From",
        to = "To",
        cc = "CC",
        bcc = "BCC",
        subject = "Subject",
        date = "Date",
        attachments = "Attachments",
        no_subject = "(No Subject)",
        no_content = "(No Content)",
        forward_attached = "[Forwarded Attachment]",
        reply_prefix = "Re:",
        reply_all_prefix = "Re:",
        forward_prefix = "Fwd:",
        original_message = "---------- Original Message ----------",
    },

    --=========================================================================
    -- Compose
    --=========================================================================
    compose = {
        new_message = "New Message",
        reply = "Reply",
        forward = "Forward",
        edit_draft = "Edit Draft",
        to = "To",
        cc = "CC",
        bcc = "BCC",
        subject = "Subject",
        body = "Body",
        attach_file = "Attach File",
        attach_from_cloud = "Attach from Cloud",
        insert_template = "Insert Template",
        insert_signature = "Insert Signature",
        save_draft = "Save Draft",
        discard = "Discard",
        send_now = "Send Now",
        schedule_send = "Schedule Send",
        request_read_receipt = "Request Read Receipt",
        request_delivery_receipt = "Request Delivery Receipt",
        priority = "Priority",
        priority_high = "High",
        priority_normal = "Normal",
        priority_low = "Low",
        formatting = "Formatting",
        plain_text = "Plain Text",
        rich_text = "Rich Text",
        html = "HTML",
    },

    --=========================================================================
    -- Status
    --=========================================================================
    status = {
        sending = "Sending...",
        sent = "Sent",
        delivered = "Delivered",
        read = "Read",
        failed = "Failed",
        saved = "Saved",
        draft_saved = "Draft Saved",
        loading = "Loading...",
        composing = "Composing",
        sending_scheduled = "Send Scheduled",
        queued = "Queued",
        retries = "Retrying",
        offline = "Offline",
        online = "Online",
        syncing = "Syncing...",
        synced = "Synced",
    },

    --=========================================================================
    -- Errors
    --=========================================================================
    error = {
        network = "Network Error",
        network_desc = "Unable to connect to server. Please check your network connection.",
        timeout = "Connection Timeout",
        timeout_desc = "Server response timeout. Please try again later.",
        auth = "Authentication Failed",
        auth_desc = "Username or password is incorrect. Please check your credentials.",
        auth_expired = "Session Expired",
        auth_expired_desc = "Your session has expired. Please sign in again.",
        server = "Server Error",
        server_desc = "Server encountered an error. Please try again later.",
        connection = "Connection Failed",
        connection_desc = "Unable to establish connection. Check server address and port.",
        send_failed = "Send Failed",
        send_failed_desc = "Failed to send email. Please check recipient address.",
        storage_full = "Storage Full",
        storage_full_desc = "Mailbox storage is full. Please clean up or upgrade capacity.",
        invalid_address = "Invalid Address",
        invalid_address_desc = "Recipient address format is incorrect.",
        attachment_too_large = "Attachment Too Large",
        attachment_too_large_desc = "Attachment exceeds the size limit.",
        unknown = "Unknown Error",
        unknown_desc = "An unknown error occurred. Please contact technical support.",
    },

    --=========================================================================
    -- Settings
    --=========================================================================
    settings = {
        title = "Settings",
        general = "General",
        account = "Account",
        appearance = "Appearance",
        compose_settings = "Compose Settings",
        signature = "Signature",
        filters = "Filters",
        rules = "Rules",
        security = "Security",
        privacy = "Privacy",
        shortcuts = "Shortcuts",
        about = "About",

        -- General Settings
        language = "Language",
        language_desc = "Choose display language",
        theme = "Theme",
        theme_light = "Light",
        theme_dark = "Dark",
        theme_auto = "Auto",
        theme_system = "Follow System",
        font_size = "Font Size",
        font_family = "Font Family",
        start_minimized = "Start Minimized",
        start_with_system = "Start with System",
        close_to_tray = "Close to Tray",
        check_interval = "Check Interval",
        check_interval_desc = "Auto-check interval for new emails",

        -- Account Settings
        account_name = "Account Name",
        email_address = "Email Address",
        display_name = "Display Name",
        reply_to = "Reply-To Address",
        imap_server = "IMAP Server",
        imap_port = "IMAP Port",
        smtp_server = "SMTP Server",
        smtp_port = "SMTP Port",
        use_ssl = "Use SSL",
        use_tls = "Use TLS",
        authentication = "Authentication Method",
        auth_password = "Password",
        auth_oauth = "OAuth 2.0",
        save_password = "Save Password",
        password_hint = "Password Hint",

        -- Appearance Settings
        compact_view = "Compact View",
        show_preview = "Show Email Preview",
        preview_lines = "Preview Lines",
        show_icons = "Show Icons",
        show_avatars = "Show Avatars",
        animate = "Animations",
        back_to_top = "Back to Top Button",

        -- Security Settings
        encryption = "Encryption",
        encryption_none = "No Encryption",
        encryption_smime = "S/MIME",
        encryption_pgp = "PGP",
        auto_encrypt = "Auto-encrypt Outgoing Mail",
        sign_messages = "Sign Messages",
        verify_signatures = "Verify Signatures",
    },

    --=========================================================================
    -- Time
    --=========================================================================
    time = {
        just_now = "Just now",
        minutes_ago = "{n} minute(s) ago",
        hours_ago = "{n} hour(s) ago",
        days_ago = "{n} day(s) ago",
        weeks_ago = "{n} week(s) ago",
        months_ago = "{n} month(s) ago",
        years_ago = "{n} year(s) ago",
        today = "Today",
        yesterday = "Yesterday",
        this_week = "This Week",
        last_week = "Last Week",
        this_month = "This Month",
        last_month = "Last Month",
    },

    --=========================================================================
    -- Plurals
    --=========================================================================
    mail_count = "{n} mail(s)",
    unread_count = "{n} unread",
    attachment_count = "{n} attachment(s)",
    selected_count = "{n} selected",
    total_count = "{n} total",

    --=========================================================================
    -- Dialogs
    --=========================================================================
    dialog = {
        confirm_delete = "Confirm Delete",
        confirm_delete_desc = "Are you sure you want to delete these items? This action cannot be undone.",
        confirm_discard = "Confirm Discard",
        confirm_discard_desc = "Are you sure you want to discard this message?",
        confirm_logout = "Confirm Logout",
        confirm_logout_desc = "Are you sure you want to sign out?",
        confirm_empty_trash = "Confirm Empty",
        confirm_empty_trash_desc = "Are you sure you want to empty the trash? All messages will be permanently deleted.",
        confirm_mark_spam = "Mark as Spam",
        confirm_mark_spam_desc = "Are you sure you want to mark these messages as spam?",
        operation_success = "Operation Successful",
        operation_failed = "Operation Failed",
        unsaved_changes = "Unsaved Changes",
        unsaved_changes_desc = "You have unsaved changes. Do you want to save?",
    },

    --=========================================================================
    -- Search
    --=========================================================================
    search = {
        placeholder = "Search mail, contacts, or folders...",
        advanced = "Advanced Search",
        from = "From",
        to = "To",
        subject = "Subject",
        body = "Body",
        attachments = "Attachments",
        date_range = "Date Range",
        date_from = "From Date",
        date_to = "To Date",
        size = "Size",
        size_large = "Larger than 5 MB",
        size_small = "Smaller than 100 KB",
        folder = "Folder",
        has_attachments = "Has Attachments",
        is_read = "Read",
        is_unread = "Unread",
        is_starred = "Starred",
        is_flagged = "Flagged",
        no_results = "No Results Found",
        search_tips = "Search Tips",
        tips = {
            "Use double quotes for exact phrase search",
            "Use AND, OR, NOT for combined searches",
            "Use from: sender to search by sender",
            "Use subject: keyword to search by subject",
            "Use has:attachment to search with attachments",
        },
    },

    --=========================================================================
    -- Contacts
    --=========================================================================
    contact = {
        name = "Name",
        email = "Email",
        phone = "Phone",
        address = "Address",
        organization = "Organization",
        title = "Title",
        notes = "Notes",
        groups = "Groups",
        add_to_contacts = "Add to Contacts",
        create_contact = "New Contact",
        edit_contact = "Edit Contact",
        delete_contact = "Delete Contact",
        import_contacts = "Import Contacts",
        export_contacts = "Export Contacts",
        no_contacts = "No Contacts",
        frequent_contacts = "Frequent Contacts",
    },

    --=========================================================================
    -- Plugins
    --=========================================================================
    plugin = {
        marketplace = "Plugin Marketplace",
        installed = "Installed",
        available = "Available",
        updates = "Updates Available",
        install = "Install",
        uninstall = "Uninstall",
        update = "Update",
        enable = "Enable",
        disable = "Disable",
        settings = "Plugin Settings",
        author = "Author",
        version = "Version",
        description = "Description",
        rating = "Rating",
        downloads = "Downloads",
        reviews = "Reviews",
        install_confirm = "Confirm Install",
        install_confirm_desc = "Are you sure you want to install this plugin?",
        uninstall_confirm = "Confirm Uninstall",
        uninstall_confirm_desc = "Are you sure you want to uninstall this plugin?",
    },

    --=========================================================================
    -- About
    --=========================================================================
    about = {
        title = "About XiYuan Mailbox",
        version = "Version",
        build = "Build",
        release_date = "Release Date",
        homepage = "Homepage",
        support = "Support",
        feedback = "Report Issue",
        changelog = "Changelog",
        license = "License",
        third_party = "Third-Party Components",
        developer = "Developer",
        maintainer = "Maintainer",
    },

    --=========================================================================
    -- Shortcuts
    --=========================================================================
    shortcut = {
        compose = "Compose New (Ctrl/Cmd + N)",
        reply = "Reply (Ctrl/Cmd + R)",
        reply_all = "Reply All (Ctrl/Cmd + Shift + R)",
        forward = "Forward (Ctrl/Cmd + Shift + F)",
        delete = "Delete (Delete)",
        archive = "Archive (E)",
        mark_read = "Mark Read (Shift + I)",
        mark_unread = "Mark Unread (Shift + U)",
        search = "Search (Ctrl/Cmd + K)",
        settings = "Settings (Ctrl/Cmd + ,)",
        refresh = "Refresh (F5)",
        next = "Next (J or ↓)",
        previous = "Previous (K or ↑)",
        open = "Open (Enter)",
        close = "Close (Esc)",
        save = "Save (Ctrl/Cmd + S)",
        send = "Send (Ctrl/Cmd + Enter)",
    },
}
