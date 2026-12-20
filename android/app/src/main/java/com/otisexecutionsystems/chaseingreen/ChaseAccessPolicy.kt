package com.otisexecutionsystems.chaseingreen

/** Presentation capabilities mirrored from Apple's SessionCapabilityProfile and DashboardView. */
internal object ChaseAccessPolicy {
    fun internal(customer: Customer?): Boolean = customer != null && !customer.isBanned &&
        (customer.isSecret || customer.isAdmin)
    fun brokerRoom(customer: Customer?): Boolean = customer != null && !customer.isBanned &&
        (customer.isGold || internal(customer))
    fun chartTools(customer: Customer?): Boolean = basicAI(customer)
    fun quantWorkbench(customer: Customer?): Boolean = internal(customer)
    fun basicAI(customer: Customer?): Boolean = customer != null && !customer.isBanned &&
        (customer.isGold || internal(customer))
    fun discovery(customer: Customer?): Boolean = customer != null && !customer.userId.isNullOrBlank() &&
        !customer.isBanned && (customer.isGold || internal(customer))
    fun discoveryResearch(customer: Customer?): Boolean = discovery(customer) && internal(customer)
    fun paidAlerts(customer: Customer?): Boolean = customer != null && !customer.isBanned &&
        (internal(customer) || customer.plan.lowercase() in setOf("gold", "premium"))
}
