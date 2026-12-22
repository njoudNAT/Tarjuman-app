//
//  HistoryView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct HistoryView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = HistoryViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CircleIconButton(systemName: "chevron.backward") { router.pop() }
                Spacer()
            }
            Text("السجل").font(.title.bold())

            Picker("", selection: $viewModel.filter) {
                ForEach(HistoryFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            List {
                ForEach(viewModel.visibleItems) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.text)
                            Text("\(item.source) · \(item.avatarName) · \(item.day)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { viewModel.toggleFavorite(item) } label: {
                            Image(systemName: item.isFavorite ? "star.fill" : "star")
                                .foregroundStyle(item.isFavorite ? Color.appYellow : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(Color.appSurface)
                    .swipeActions {
                        Button(role: .destructive) { viewModel.delete(item) } label: {
                            Label("حذف", systemImage: "trash")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .padding()
        .background(Color.appBackground.ignoresSafeArea())
    }
}

#Preview { HistoryView().environment(Router()) }



