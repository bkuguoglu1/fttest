import Foundation
import CoreData

public final class CoreDataStack {
    public enum StoreKind {
        case inMemory
        case sqlite(url: URL)
    }

    public let container: NSPersistentContainer

    public init(name: String = "FETApp", kind: StoreKind = .inMemory) {
        let model = CoreDataModelBuilder.makeModel()
        container = NSPersistentContainer(name: name, managedObjectModel: model)

        let description: NSPersistentStoreDescription
        switch kind {
        case .inMemory:
            description = NSPersistentStoreDescription()
            description.type = NSInMemoryStoreType
        case .sqlite(let url):
            description = NSPersistentStoreDescription(url: url)
            description.type = NSSQLiteStoreType
        }

        description.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
        description.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)
        container.persistentStoreDescriptions = [description]

        container.loadPersistentStores { _, error in
            if let error {
                fatalError("Failed to load persistent store: \(error)")
            }
        }
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    public func newBackgroundContext() -> NSManagedObjectContext {
        let ctx = container.newBackgroundContext()
        ctx.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        ctx.automaticallyMergesChangesFromParent = true
        return ctx
    }
}
