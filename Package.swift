// swift-tools-version: 5.9
import PackageDescription
let package = Package(name:"NeptuneCore",products:[.library(name:"NeptuneCore",targets:["NeptuneCore"])],targets:[.target(name:"NeptuneCore",path:"Shared",exclude:["Connectivity.swift","DesignSystem"],sources:["Models.swift","Archive.swift","Storage.swift"]),.testTarget(name:"NeptuneCoreTests",dependencies:["NeptuneCore"],path:"Tests")])
