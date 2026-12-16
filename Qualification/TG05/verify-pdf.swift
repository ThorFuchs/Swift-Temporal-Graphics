import Foundation
import CoreGraphics

// Use the actual PDF parser rather than probing compressed PDF bytes.
guard CommandLine.arguments.count == 2,
      let pdf = CGPDFDocument(URL(fileURLWithPath:CommandLine.arguments[1]) as CFURL),
      pdf.numberOfPages == 1, let page = pdf.page(at:1)
else { fatalError("Expected one readable PDF page") }
let box = page.getBoxRect(.mediaBox)
let w = Double(box.width), h = Double(box.height)
guard abs(Double(box.minX)) < 0.01, abs(Double(box.minY)) < 0.01,
      abs(w-841.8898)<0.2, abs(h-595.2756)<0.2
else { fatalError("Unexpected physical MediaBox: \(box)") }
let data = try JSONSerialization.data(withJSONObject:["page_count":1,"width_points":w,"height_points":h],options:[.sortedKeys])
print(String(decoding:data,as:UTF8.self))
