import CoreML
import Foundation

let path = CommandLine.arguments[1]
let url = URL(fileURLWithPath: path)

do {
    let compiledUrl = try MLModel.compileModel(at: url)
    let model = try MLModel(contentsOf: compiledUrl)
    let description = model.modelDescription
    
    print("Inputs:")
    for input in description.inputDescriptionsByName {
        let name = input.key
        let feature = input.value
        print("  \(name): \(feature.type)")
        if let multi = feature.multiArrayConstraint {
            print("    Shape: \(multi.shape)")
            print("    DataType: \(multi.dataType)")
        }
    }
    
    print("\nOutputs:")
    for output in description.outputDescriptionsByName {
        let name = output.key
        let feature = output.value
        print("  \(name): \(feature.type)")
        if let multi = feature.multiArrayConstraint {
            print("    Shape: \(multi.shape)")
            print("    DataType: \(multi.dataType)")
        }
    }
} catch {
    print("Error: \(error)")
}
