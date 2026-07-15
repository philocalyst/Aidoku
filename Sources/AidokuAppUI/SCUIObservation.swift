//
//  SCUIObservation.swift
//  AidokuAppUI
//
//  Foundation re-exports Combine’s `Published` / `ObservableObject` on Apple
//  platforms, which collides with SwiftCrossUI’s observation types. Module-
//  local typealiases force SCUI’s variants for every file in this target.
//

import SwiftCrossUI

public typealias ObservableObject = SwiftCrossUI.ObservableObject
public typealias Published = SwiftCrossUI.Published
