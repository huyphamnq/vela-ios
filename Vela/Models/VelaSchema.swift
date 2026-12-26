import SwiftData

enum VelaSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            Wallet.self,
            Category.self,
            CategoryBudget.self,
            DebtRecord.self,
            Transaction.self,
            Bill.self,
            BillPayment.self,
            SavingsGoal.self,
            SavingsContribution.self,
            BudgetSettings.self
        ]
    }
}

enum VelaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [VelaSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
