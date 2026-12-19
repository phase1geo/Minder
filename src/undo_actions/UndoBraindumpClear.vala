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

public class UndoBraindumpClear : UndoItem {

  private Array<string> _ideas;

  //-------------------------------------------------------------
  // Default constructor
  public UndoBraindumpClear( Array<string> ideas ) {
    base( _( "braindump clear" ) );
    _ideas = new Array<string>();
    for( int i=0; i<ideas.length; i++ ) {
      _ideas.append_val( ideas.index( i ) );
    }
  }

  //-------------------------------------------------------------
  // Performs an undo operation for this data
  public override void undo( MindMap map ) {
    for( int i=0; i<_ideas.length; i++ ) {
      map.model.braindump.append_val( _ideas.index( i ) );
    }
    map.win.braindump.set_list( map );
  }

  //-------------------------------------------------------------
  // Performs a redo operation
  public override void redo( MindMap map ) {
    map.model.braindump.remove_range( 0, map.model.braindump.length );
    map.win.braindump.set_list( map );
  }

}
