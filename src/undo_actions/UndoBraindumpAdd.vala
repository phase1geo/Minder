/*
* Copyright (c) 2018-2026 (https://github.com/phase1geo/Minder)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
* Authored by: Trevor Williams <phase1geo@gmail.com>
*/

using Gtk;

public class UndoBraindumpAdd : UndoItem {

  private string _text;
  private int    _index;

  //-------------------------------------------------------------
  // Default constructor
  public UndoBraindumpAdd( string text, int index ) {
    base( _( "braindump add" ) );
    _text  = text;
    _index = index;
  }

  //-------------------------------------------------------------
  // Performs an undo operation for this data
  public override void undo( MindMap map ) {
    map.model.braindump.remove_index( _index );
    map.win.braindump.remove_idea( _index );
  }

  //-------------------------------------------------------------
  // Performs a redo operation
  public override void redo( MindMap map ) {
    map.model.braindump.insert_val( _index, _text );
    map.win.braindump.add_idea( map, _text, _index );
  }

}
